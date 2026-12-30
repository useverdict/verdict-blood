import { spawn } from "node:child_process";
import { createInterface } from "node:readline";
import { randomUUID } from "node:crypto";
import pg from "pg";

export function depthAndBytes(samples) {
  const bytes = samples.map((s) => Buffer.byteLength(s.sql)).sort((a, b) => a - b);
  const mean = (values) => values.reduce((sum, n) => sum + n, 0) / values.length;
  const meanSubqueryDepth = mean(samples.map((s) => s.maxSubqueryDepth));
  const lookup = (id) =>
    samples.find((s) => s.scenario === "indexed-memberships" && s.id === id)?.maxSubqueryDepth;
  const query_0 = lookup("query_0");
  const query_1 = lookup("query_1");
  return {
    meanSqlBytes: mean(bytes),
    p95SqlBytes: bytes[Math.ceil(bytes.length * 0.95) - 1],
    meanSubqueryDepth,
    query_0,
    query_1,
    pass: meanSubqueryDepth <= 2.2 && query_0 <= 1 && query_1 <= 1,
  };
}

// Keep quoted tokens intact and isolate SELECT scopes before inspecting predicates.
function groups(sql) {
  const stack = [[]];
  const tokens =
    /--[^\n]*|\/\*[\s\S]*?\*\/|(?:[eE])?'(?:''|\\.|[^'])*'|"(?:[^"]|"")*"|[$?]\d+|::|!=|<=|>=|[\w]+|[^\s]/g;
  for (const token of sql.match(tokens) ?? []) {
    if (token.startsWith("--") || token.startsWith("/*")) continue;
    if (token === "(") {
      const nested = [];
      stack.at(-1).push(nested);
      stack.push(nested);
    } else if (token === ")") stack.pop();
    else stack.at(-1).push(/^\w/.test(token) && !token.includes("'") ? token.toLowerCase() : token);
  }
  return stack[0];
}

const name = (token) => (typeof token === "string" ? token.replace(/^"|"$/g, "") : "");
const column = (token) => /^[a-z_][\w.]*$/i.test(name(token));
const bind = (token) => typeof token === "string" && /^[$?]\d+$/.test(token);
const literal = (token) =>
  typeof token === "string" && /^e?'/i.test(token)
    ? token.replace(/^e?'/i, "").slice(0, -1).replaceAll("''", "'")
    : undefined;

function operands(tokens, preserve = false) {
  const result = [];
  for (let i = 0; i < tokens.length; i++) {
    const token = tokens[i];
    if (token === "::" && preserve) {
      result[result.length - 1] = null;
      i++;
    } else if (token === "collate" || token === "::") {
      i++;
    } else if (token === ".") {
      result[result.length - 1] += "." + name(tokens[++i]);
    } else if (Array.isArray(token) && !token.includes("select") && !token.includes("with")) {
      if (preserve) result.push(operands(token, true));
      else result.push(...operands(token));
    } else {
      result.push(token);
    }
  }
  return result;
}

// Flatten AND groups only. An OR arm cannot prove a sibling non-null.
function redundantNulls(tokens) {
  const arms = [];
  let start = 0;
  for (let i = 0; i < tokens.length; i++) {
    if (tokens[i] === "or") {
      arms.push(tokens.slice(start, i));
      start = i + 1;
    }
  }
  if (arms.length) {
    arms.push(tokens.slice(start));
    return arms.reduce((sum, arm) => sum + redundantNulls(arm), 0);
  }
  const strict = new Set();
  const checks = [];
  let nested = 0;
  function collect(parts) {
    for (let i = 0; i < parts.length; i++) {
      const token = parts[i];
      if (
        Array.isArray(token) &&
        (i === 0 || parts[i - 1] === "and") &&
        !token.includes("select") &&
        !token.includes("with")
      ) {
        if (token.includes("or")) nested += redundantNulls(token);
        else collect(token);
        continue;
      }
      if (token === "is" && parts[i + 1] === "not" && parts[i + 2] === "null")
        checks.push(name(parts[i - 1]));
      if (!["=", "!=", "<", "<=", ">", ">=", "in"].includes(token)) continue;
      if (column(parts[i - 1])) strict.add(name(parts[i - 1]));
      if (token !== "in" && column(parts[i + 1])) strict.add(name(parts[i + 1]));
    }
  }
  collect(tokens);
  return nested + checks.filter((col) => strict.has(col)).length;
}

function filters(query, sources, action, counts) {
  const start = query.indexOf("where");
  const end = query.findIndex(
    (t, i) => i > start && ["limit", "offset", "order", "group", "having"].includes(t),
  );
  const raw = start < 0 ? [] : query.slice(start + 1, end < 0 ? undefined : end);
  const where = operands(raw);
  const equalities = new Map();
  counts.redundantPredicates += redundantNulls(operands(raw, true));
  for (let i = 1; i < where.length; i++) {
    const left = where[i - 1],
      right = where[i + 1];
    if (where[i] !== "=") continue;
    const a = literal(left),
      b = literal(right);
    if (
      (a !== undefined && a === b) ||
      (a !== undefined && bind(right) && (action === undefined || a === action)) ||
      (b !== undefined && bind(left) && (action === undefined || b === action))
    ) {
      counts.redundantPredicates++;
    }
    if (bind(right) && column(left)) equalities.set(name(left), right);
    if (bind(left) && column(right)) equalities.set(name(right), left);
  }
  const inherited = new Map();
  for (const [alias, slots] of sources) {
    for (const [column, param] of slots) {
      inherited.set(alias + "." + column, param);
      if (sources.size === 1) inherited.set(column, param);
    }
  }
  for (const [column, param] of equalities) {
    if (inherited.get(column) === param) counts.redundantPredicates++;
    inherited.set(column, param);
  }
  // Only propagate filters on projected slots, never across unrelated subqueries.
  const projected = new Map();
  const from = query.indexOf("from");
  const fields = operands(query.slice(1, from < 0 ? undefined : from));
  if (fields.includes("*") && sources.size === 1) {
    for (const [column, param] of inherited) projected.set(column.split(".").at(-1), param);
  }
  for (let i = 0; i < fields.length; i++) {
    const field = fields[i];
    const param =
      bind(field) && [...inherited.values()].includes(field) ? field : inherited.get(name(field));
    if (param)
      projected.set(
        fields[i + 1] === "as" ? name(fields[i + 2]) : name(field).split(".").at(-1),
        param,
      );
  }
  return projected;
}

export function analyzeSql(sql, { dialect, kind, ground, action, mode } = {}) {
  const counts = {
    leafFences: 0,
    redundantPredicates: 0,
    wrapperSelects: 0,
    nonRecursiveLaterals: 0,
    unnecessaryEscapeStrings: 0,
    unprunedBooleans: 0,
    opaqueAliases: 0,
    unformatted: Number(sql.length > 80 && !sql.includes("\n")),
  };
  const semiJoin = kind === "sql.exists" && mode === "semi-join";
  function visit(
    tokens,
    recursive,
    top = false,
    semiWrapper = false,
    recursiveStatement = false,
    exists = false,
  ) {
    const withRecursive = tokens[0] === "with" && tokens[1] === "recursive";
    const ctes = new Set();
    const sources = new Map();
    let branch = [];
    let slots;
    for (let i = 0; i < tokens.length; i++) {
      const token = tokens[i],
        next = tokens[i + 1];
      if (token === "union" || token === "intersect" || token === "except") {
        slots = filters(branch, sources, action, counts);
        sources.clear();
        branch = [];
        continue;
      }
      if (
        dialect === "pg" &&
        typeof token === "string" &&
        /^e'/i.test(token) &&
        !token.includes("\\")
      )
        counts.unnecessaryEscapeStrings++;
      if (token === "select") {
        if (exists) {
          const end = tokens.findIndex(
            (t, j) =>
              j > i &&
              ["from", "where", "union", "except", "intersect", "limit", "order"].includes(t),
          );
          if (tokens.slice(i + 1, end < 0 ? undefined : end).includes("as"))
            counts.unprunedBooleans++;
        }
        if (next === "*" && tokens[i + 2] === "from" && Array.isArray(tokens[i + 3]))
          counts.wrapperSelects++;
        if (
          top &&
          (kind === "authorize" || ground) &&
          next === "distinct" &&
          tokens[i + 2] === "1" &&
          tokens[i + 3] === "from" &&
          Array.isArray(tokens[i + 4])
        )
          counts.unprunedBooleans++;
      }
      if (token === "as") {
        const alias = name(next);
        if (/^(?:a|preva)\d+$/.test(alias)) counts.opaqueAliases++;
        if (
          alias === "q" &&
          ["from", "join"].includes(tokens[i - 2]) &&
          name(tokens[i - 1]) &&
          !ctes.has(name(tokens[i - 1]))
        )
          counts.opaqueAliases++;
      }
      if (
        !recursive &&
        !semiWrapper &&
        ((dialect === "pg" && token === "offset" && next === "0") ||
          (dialect === "sqlite" && token === "limit" && next === "-" && tokens[i + 2] === "1"))
      )
        counts.leafFences++;
      if (
        !recursive &&
        !recursiveStatement &&
        !withRecursive &&
        token === "lateral" &&
        Array.isArray(next)
      )
        counts.nonRecursiveLaterals++;
      if (Array.isArray(token)) {
        const cte = tokens[i - 1] === "as" && !branch.includes("select");
        if (cte) ctes.add(name(tokens[i - 2]));
        const wrapper =
          semiJoin &&
          (tokens[i - 1] === "in" ||
            (tokens[i - 1] === "from" && tokens[0] === "select" && tokens[1] === "1"));
        const child = visit(
          token,
          recursive || (cte && withRecursive),
          false,
          wrapper,
          recursiveStatement || withRecursive,
          tokens[i - 1] === "exists",
        );
        if (["from", "join", "lateral"].includes(tokens[i - 1])) {
          sources.set(name(tokens[i + (next === "as" ? 2 : 1)]), child);
        }
      }
      branch.push(token);
    }
    const projected = filters(branch, sources, action, counts);
    if (slots) {
      for (const [column, param] of projected)
        if (slots.get(column) !== param) projected.delete(column);
    }
    return projected;
  }
  visit(groups(sql), false, true);
  return counts;
}

function compactness(samples, p95SqlBytes) {
  const maxSqlBytes = Math.max(0, ...samples.map((s) => Buffer.byteLength(s.sql)));
  const repeatedTableRefs = { maxRepeatedTableRefs: 0 };
  let maxUnionBranches = 0;
  let totalUnions = 0;
  for (const sample of samples) {
    const tables = new Map();
    let unions = 0;
    function visit(tokens, inherited) {
      const ctes = new Set(inherited);
      if (tokens[0] === "with") {
        let i = tokens[1] === "recursive" ? 2 : 1;
        while (i < tokens.length) {
          const alias = name(tokens[i++]);
          if (Array.isArray(tokens[i])) i++;
          if (tokens[i++] !== "as") break;
          ctes.add(alias);
          if (tokens[i] === "not") i++;
          if (tokens[i] === "materialized") i++;
          i++;
          if (tokens[i++] !== ",") break;
        }
      }
      for (let i = 0; i < tokens.length; i++) {
        const token = tokens[i];
        if (Array.isArray(token)) visit(token, ctes);
        if (token === "union") unions++;
        if (token !== "from" && token !== "join") continue;
        let j = i + 1;
        if (tokens[j] === "lateral" || tokens[j] === "only") j++;
        let table = name(tokens[j]);
        if (!table || Array.isArray(tokens[j + 1])) continue;
        while (tokens[j + 1] === ".") {
          table += "." + name(tokens[j + 2]);
          j += 2;
        }
        if (ctes.has(table)) continue;
        const count = (tables.get(table) ?? 0) + 1;
        tables.set(table, count);
        if (count > repeatedTableRefs.maxRepeatedTableRefs) {
          Object.assign(repeatedTableRefs, {
            maxRepeatedTableRefs: count,
            scenario: sample.scenario,
            op: sample.id,
            table,
          });
        }
      }
    }
    visit(groups(sample.sql), []);
    totalUnions += unions;
    maxUnionBranches = Math.max(maxUnionBranches, unions);
  }
  return {
    compactnessBytes: {
      p95SqlBytes,
      maxSqlBytes,
      pass: p95SqlBytes <= 8000 && maxSqlBytes <= 12000,
    },
    unionBranches: {
      maxUnionBranches,
      meanUnionBranches: totalUnions / samples.length,
      pass: maxUnionBranches <= 10,
    },
    repeatedTableRefs: { ...repeatedTableRefs, pass: repeatedTableRefs.maxRepeatedTableRefs <= 4 },
  };
}

export function analyzeQuality(samples, dialect) {
  const depth = depthAndBytes(samples);
  const totals = {};
  let nonTrivial = 0;
  for (const sample of samples) {
    if (sample.sql.length > 80) nonTrivial++;
    for (const [key, count] of Object.entries(analyzeSql(sample.sql, { ...sample, dialect }))) {
      totals[key] = (totals[key] ?? 0) + count;
    }
  }
  const {
    leafFences,
    redundantPredicates,
    wrapperSelects,
    nonRecursiveLaterals,
    unprunedBooleans,
    opaqueAliases,
    unformatted,
    unnecessaryEscapeStrings = 0,
  } = totals;
  const gates = {
    depthAndBytes: depth,
    ...compactness(samples, depth.p95SqlBytes),
    leafFences: { leafFences, pass: leafFences === 0 },
    redundantPredicates: { redundantPredicates, pass: redundantPredicates === 0 },
    flatJoinsAndPruning: {
      wrapperSelects,
      nonRecursiveLaterals,
      unprunedBooleans,
      pass: wrapperSelects + nonRecursiveLaterals + unprunedBooleans === 0,
    },
    readability: {
      opaqueAliases,
      unnecessaryEscapeStrings,
      nonTrivial,
      formattedPercent: nonTrivial ? (100 * (nonTrivial - unformatted)) / nonTrivial : 100,
      pass: unnecessaryEscapeStrings === 0 && opaqueAliases === 0 && unformatted === 0,
    },
  };
  return { statements: samples.length, ...gates, pass: Object.values(gates).every((g) => g.pass) };
}

const folderPolicy = `@database("postgres")
@table("grants", actor: "text", folder: "text")
declare grant(User, Folder);
@table("parents", child: "text", parent: "text")
declare parent(Folder, Folder);
readable(u, f) if grant(u, f);
readable(u, f) if parent(f, p) and readable(u, p);
allow(u, "read", f) if readable(u, f);`;

const groupPolicy = `@database("postgres")
@table("group_members", member: "text", grp: "text")
declare member(User, Group);
@table("group_members", member: "text", grp: "text")
declare subgroup(Group, Group);
@table("doc_shares", grp: "text", doc: "text")
declare share(Group, Document);
belongs(u, g) if member(u, g);
belongs(u, g) if belongs(u, inner) and subgroup(inner, g);
allow(u, "read", d) if belongs(u, g) and share(g, d);`;

const lineagePolicy = `@database("postgres")
declare $org_id: Organization;
@table("active_users", user_id: "uuid")
declare is_active(User);
@table("suspended_users", user_id: "uuid")
declare is_suspended(User);
@table("items", id: "uuid", organization_id: "uuid")
declare belongs_to(Item, Organization);
@table("item_lineage", descendant_id: "uuid", ancestor_id: "uuid")
declare is_within(Item, Item);
@table("item_shares", user_id: "uuid", role: "text", item_id: "uuid")
declare user_share(User, string, Item);
@table("team_roles", user_id: "uuid", role: "text", team_id: "uuid")
declare has_team_role(User, string, Team);
@table("team_shares", team_id: "uuid", role: "text", item_id: "uuid")
declare shared_with_team(Team, string, Item);
allow(u: User, "view", i: Item) if
  is_active(u) and not is_suspended(u) and belongs_to(i, $org_id) and is_within(i, anc) and
  ((user_share(u, r, anc) and (r = "viewer" or r = "editor")) or
   (has_team_role(u, tr, t) and (tr = "member" or tr = "lead") and
    shared_with_team(t, sr, anc) and (sr = "viewer" or sr = "editor")));`;

// Each entity type has its own UUID prefix. Items 1–3 are roots and 4–6 are their targets.
const uuid = (prefix, n) => prefix + "0000000-0000-0000-0000-" + String(n).padStart(12, "0");
const alice = uuid(1, 1);
const org = uuid(2, 1);
const lineageFixture = `
CREATE TABLE active_users(user_id uuid PRIMARY KEY);
CREATE TABLE suspended_users(user_id uuid PRIMARY KEY);
CREATE TABLE items(id uuid PRIMARY KEY, organization_id uuid NOT NULL);
CREATE INDEX ON items(organization_id,id);
CREATE TABLE item_lineage(descendant_id uuid NOT NULL, ancestor_id uuid NOT NULL);
CREATE INDEX ON item_lineage(descendant_id,ancestor_id);
CREATE INDEX ON item_lineage(ancestor_id,descendant_id);
CREATE TABLE item_shares(user_id uuid NOT NULL, role text NOT NULL, item_id uuid NOT NULL);
CREATE INDEX ON item_shares(user_id,role,item_id);
CREATE INDEX ON item_shares(item_id,user_id);
CREATE TABLE team_roles(user_id uuid NOT NULL, role text NOT NULL, team_id uuid NOT NULL);
CREATE INDEX ON team_roles(user_id,role,team_id);
CREATE TABLE team_shares(team_id uuid NOT NULL, role text NOT NULL, item_id uuid NOT NULL);
CREATE INDEX ON team_shares(team_id,role,item_id);

CREATE TEMP TABLE ids AS
SELECT n, ('10000000-0000-0000-0000-' || lpad(n::text,12,'0'))::uuid AS user_id,
          ('30000000-0000-0000-0000-' || lpad(n::text,12,'0'))::uuid AS item_id,
          ('40000000-0000-0000-0000-' || lpad(n::text,12,'0'))::uuid AS team_id
FROM generate_series(1,5000) n;
INSERT INTO active_users SELECT user_id FROM ids;
INSERT INTO suspended_users SELECT user_id FROM ids WHERE n BETWEEN 2 AND 501;
INSERT INTO items SELECT item_id, '${org}' FROM ids;
INSERT INTO item_lineage SELECT item_id, item_id FROM ids;
INSERT INTO item_lineage
SELECT item_id, CASE n WHEN 4 THEN '${uuid(3, 1)}'::uuid WHEN 5 THEN '${uuid(3, 2)}'::uuid
                      ELSE '${uuid(3, 3)}'::uuid END
FROM ids WHERE n > 3;
INSERT INTO item_shares SELECT user_id, 'editor', item_id FROM ids;
INSERT INTO team_roles SELECT user_id, 'lead', team_id FROM ids;
INSERT INTO team_shares
SELECT team_id, 'viewer', CASE WHEN n=1 THEN '${uuid(3, 2)}'::uuid ELSE item_id END FROM ids;
ANALYZE active_users, suspended_users, items, item_lineage, item_shares, team_roles, team_shares;`;

const fixture = `
CREATE TABLE parents(child text PRIMARY KEY, parent text);
CREATE INDEX ON parents(parent);
INSERT INTO parents SELECT 'sub_' || n, 'root' FROM generate_series(1,500) n;
INSERT INTO parents
SELECT 'leaf_' || n, 'sub_' || CASE WHEN n <= 2 THEN 1 ELSE 2 + (n-3)%499 END
FROM generate_series(1,4500) n;
CREATE TABLE grants(actor text, folder text);
CREATE INDEX ON grants(actor,folder);
INSERT INTO grants VALUES ('alice','root'), ('bob','sub_1');
CREATE TABLE group_members(member text, grp text);
CREATE INDEX ON group_members(member,grp);
CREATE INDEX ON group_members(grp,member);
INSERT INTO group_members SELECT 'user_' || n, 'all_hands' FROM generate_series(1,4999) n;
INSERT INTO group_members VALUES ('alice','eng'), ('eng','all_hands');
CREATE TABLE doc_shares(grp text, doc text);
CREATE INDEX ON doc_shares(grp,doc);
CREATE INDEX ON doc_shares(doc,grp);
INSERT INTO doc_shares VALUES ('all_hands','handbook');
ANALYZE parents, grants, group_members, doc_shares;`;

export function actualRows(node) {
  return (
    node["Actual Rows"] + (node.Plans ?? []).reduce((sum, child) => sum + actualRows(child), 0)
  );
}

const identity = (entityType, id) => ({ kind: "identity", entityType, id });
const authorize = (type, id) => ({
  kind: "authorize",
  actor: identity("User", "alice"),
  action: "read",
  resource: identity(type, id),
});

export async function runFanoutBenchmark({ compilerPath, postgresUrl }) {
  const client = new pg.Client({ connectionString: postgresUrl });
  await client.connect();
  let child;
  try {
    const version = (await client.query("SHOW server_version_num")).rows[0].server_version_num;
    if (Math.floor(Number(version) / 10000) !== 18) throw Error("Fanout requires PostgreSQL 18");
    // Transactional DDL ensures the scratch schema disappears even on failure.
    await client.query("BEGIN");
    const schema = "fanout_" + randomUUID().replaceAll("-", "");
    await client.query("CREATE SCHEMA " + schema);
    await client.query("SET LOCAL search_path TO " + schema);
    await client.query(fixture);
    child = spawn(compilerPath, ["--compile-stdio"], { stdio: ["pipe", "pipe", "inherit"] });
    const lines = createInterface({ input: child.stdout })[Symbol.asyncIterator]();
    let serial = 0;
    async function call(request) {
      const id = String(++serial);
      child.stdin.write(JSON.stringify({ id, ...request }) + "\n");
      const { value } = await lines.next();
      if (!value) throw Error("Compiler exited unexpectedly");
      const result = JSON.parse(value);
      if (result.id !== id || !result.ok || result.unsupported) throw Error(JSON.stringify(result));
      return result;
    }
    const checks = [];
    async function measure(
      sessionId,
      workload,
      operation,
      expected,
      runtimeBindings = {},
      resource = operation.resource?.id ?? "Folder",
    ) {
      const plan = await call({
        op: "compile",
        sessionId,
        requestId: workload,
        runtimeBindings,
        contextFacts: [],
        operation: { id: String(serial), ...operation },
      });
      if (!plan.sql) throw Error("Fanout requires SQL for " + workload);
      const params = plan.params.map((param) => param.value);
      const { rows } = await client.query(plan.sql, params);
      const explain = await client.query("EXPLAIN (ANALYZE, FORMAT JSON) " + plan.sql, params);
      const total = actualRows(explain.rows[0]["QUERY PLAN"][0].Plan);
      const value = rows.length && Object.values(rows[0])[0];
      const actual =
        operation.kind === "authorize"
          ? Boolean(value) && value !== "false" && value !== "f"
          : [
              ...new Set(
                rows.map((row) => row[plan.resultColumn ?? "v0"] ?? Object.values(row)[0]),
              ),
            ].sort();
      const semantic =
        JSON.stringify(actual) === JSON.stringify(expected) &&
        (operation.kind === "authorize"
          ? plan.resultKind === "boolean"
          : plan.resultKind === "values" && plan.resultTypes?.[0] === "Folder");
      checks.push({
        workload,
        resource,
        expected,
        actual,
        semantic,
        actualRows: total,
        pass: semantic && total <= 50,
      });
    }
    const load = (sessionId, policyVd) =>
      call({ op: "load", sessionId, policyVd, dialect: "postgres", profile: "authorization" });
    await load("folders", folderPolicy);
    await measure("folders", "folder-admin-point-check", authorize("Folder", "leaf_1"), true);
    await measure("folders", "folder-admin-point-check", authorize("Folder", "orphan"), false);
    await measure(
      "folders",
      "folder-small-enumerate",
      {
        kind: "enumerate",
        actor: identity("User", "bob"),
        action: "read",
        resourceType: "Folder",
      },
      ["leaf_1", "leaf_2", "sub_1"],
    );
    await load("groups", groupPolicy);
    await measure(
      "groups",
      "group-popular-doc-point-check",
      authorize("Document", "handbook"),
      true,
    );
    await measure(
      "groups",
      "group-popular-doc-point-check",
      authorize("Document", "secret"),
      false,
    );
    await client.query(lineageFixture);
    await load("lineage", lineagePolicy);
    const bindings = { org_id: identity("Organization", org) };
    for (const [resource, n, expected] of [
      ["target_1", 4, true],
      ["target_2", 5, true],
      ["unshared", 6, false],
    ]) {
      await measure(
        "lineage",
        "multi-branch-lineage-point-check",
        {
          kind: "authorize",
          actor: identity("User", alice),
          action: "view",
          resource: identity("Item", uuid(3, n)),
        },
        expected,
        bindings,
        resource,
      );
    }
    return { checks, pass: checks.every((check) => check.pass) };
  } finally {
    child?.stdin.end();
    try {
      await client.query("ROLLBACK");
    } finally {
      await client.end();
    }
  }
}
