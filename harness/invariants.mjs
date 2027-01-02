import assert from "node:assert/strict";
import { readFileSync, writeFileSync } from "node:fs";
import {
  BundleWorker,
  renderPolicyVd,
  scenarios,
  parseScenarioPolicy,
} from "@useverdict/conformance";
import { compare, fuzzInvariants, mine, verifyInvariantProof } from "./fuzz-invariants.mjs";
import { verifyInvariants } from "./verify-invariants.mjs";
import { fileURLToPath } from "node:url";

const identity = (entityType, id) => ({ kind: "identity", entityType, id });
const variable = (name, typeName) => ({ kind: "var", name, typeName });
const constant = (value) => ({ kind: "const", value });
const atom = (predicate, ...terms) => ({ kind: "atom", predicate, terms });
const doc = (id) => identity("Document", id);
const org = (id) => identity("Organization", id);
const user = (id) => identity("User", id);
const d = variable("d", "Document"),
  o = variable("o", "Organization"),
  t = variable("t", "Organization"),
  u = variable("u", "User");
const read = { kind: "string", value: "read" };
const docRows = [
  [doc("a"), org("one")],
  [doc("b"), org("one")],
];

function integerType(dialect) {
  return dialect === "pg" ? "bigint" : "integer";
}

function fixture(seed, dialect, relations, clauses, requests) {
  const bundle = {
    seed,
    version: 1,
    level: "physical-sql",
    capabilities: ["core-mapped-" + dialect],
    declarations: {
      entities: ["User", "Document", "Organization"],
      predicates: [],
      globals: [],
      tables: [],
    },
    rules: { helpers: [], allows: [], denies: [] },
    groundFacts: [],
    physicalTables: [],
    requests,
  };
  for (const [name, rows] of Object.entries(relations)) {
    const argTypes = rows ? rows[0].map((v) => v.entityType ?? v.kind) : ["Organization"];
    bundle.declarations.predicates.push({ name, kind: "fact", argTypes, acceptContext: !rows });
    if (!rows) continue;
    const columns = argTypes.map((termType, i) => ({ column: "c" + i, termType }));
    bundle.declarations.tables.push({ predicate: name, tableName: name, columns });
    bundle.physicalTables.push({
      tableName: name,
      columns: columns.map((c) => ({
        name: c.column,
        sqlType: c.termType === "int" ? integerType(dialect) : "text",
        nullable: false,
      })),
      indexes: [{ name: name + "_key", method: "btree", columns: ["c0"] }],
      rows: rows.map((row) => Object.fromEntries(row.map((v, i) => ["c" + i, v]))),
    });
  }
  for (const [i, [head, ...items]] of clauses.entries()) {
    const group =
      head.predicate === "allow" ? "allows" : head.predicate === "deny" ? "denies" : "helpers";
    if (
      group === "helpers" &&
      !bundle.declarations.predicates.some((p) => p.name === head.predicate)
    )
      bundle.declarations.predicates.push({
        name: head.predicate,
        kind: "derived",
        argTypes: head.terms.map((v) => v.typeName),
      });
    bundle.rules[group].push({
      id: "rule_" + i,
      head,
      body: items.length === 1 ? items[0] : { kind: "and", items },
    });
  }
  bundle.renderedPolicyVd = renderPolicyVd(bundle);
  return bundle;
}
const request = (id, contextFacts, operations) => ({
  id,
  contextFacts,
  operations,
  runtimeBindings: {},
});
const query = (id, predicate, ...args) => ({ id, kind: "query", predicate, args });
const tenant = (id) => ({ predicate: "rls_tenant", terms: [org(id)] });
const pin = "@data_invariant assume o = t if doc_org(d,o) and rls_tenant(t);";
const visible = atom("visible", d);
const docs = atom("doc_org", d, o);
function showcases(dialect) {
  const docQuery = query("lookup", "visible", { bound: doc("a") });
  const grant = atom("allow", u, constant(read), constant(doc("a")));
  const deny = atom("deny", u, constant(read), constant(doc("a")));
  const auth = (actor) => ({
    id: "access",
    kind: "enumerate",
    actor: user(actor),
    action: "read",
    resourceType: "Document",
  });
  const admin = atom("admin", u),
    member = atom("member", u);
  const access = { admin: [[user("a")]], contractor: [[user("b")]], guest: [[user("b")]] };
  const exclusive = "@data_invariant assume not (admin(u) and contractor(u));";
  const arms = [
    [grant, admin],
    [deny, atom("contractor", u)],
  ];
  return [
    [
      fixture(
        "self-join",
        dialect,
        { doc_org: docRows },
        [[visible, docs, atom("doc_org", d, t)]],
        [request("lookup", [], [docQuery])],
      ),
      "@data_invariant assume o = t if doc_org(d,o) and doc_org(d,t);",
    ],
    [fixture("deny", dialect, access, arms, [request("access", [], [auth("a")])]), exclusive],
    [
      fixture(
        "partial",
        dialect,
        access,
        [...arms, [grant, atom("guest", u)]],
        [request("access", [], [auth("b")])],
      ),
      exclusive,
    ],
    [
      fixture(
        "implication",
        dialect,
        { admin: access.admin, member: [[user("a")], [user("b")]] },
        [
          [atom("eligible", u), admin, member],
          [atom("eligible", u), member],
        ],
        [request("lookup", [], [query("eligible", "eligible", { bound: user("a") })])],
      ),
      "@data_invariant assume member(u) if admin(u);",
    ],
    [
      fixture(
        "tenant",
        dialect,
        { doc_org: docRows, rls_tenant: null },
        [[visible, docs, atom("rls_tenant", o)]],
        [request("present", [tenant("one")], [docQuery]), request("absent", [], [docQuery])],
      ),
      pin,
    ],
  ];
}

// Construct rows from a composite key, then materialize both implied relations.
export function forwardCase(dialect, seed) {
  const actor = user("forward_" + seed),
    resource = doc("forward_" + seed),
    tenant = org("forward_" + seed);
  const rows = [[resource, tenant, actor]];
  const pairs = [[resource, tenant]];
  const operations = [
    { id: "authorize", kind: "authorize", actor, action: "read", resource },
    { id: "enumerate", kind: "enumerate", actor, action: "read", resourceType: "Document" },
    { id: "filter", kind: "filter", actor, action: "read", candidates: [resource] },
    query("query", "visible", { bound: resource }),
    {
      id: "exists",
      kind: "sql.isAuthorized",
      actor,
      action: "read",
      correlated: true,
      candidateDomain: [resource],
    },
    {
      id: "sql-enumerate",
      kind: "sql.authorizedIds",
      actor,
      action: "read",
      resourceType: "Document",
      candidateDomain: [resource],
    },
    { id: "prove", kind: "prove", predicate: "visible", terms: [resource] },
  ];
  const data = fixture(
    "forward-" + seed,
    dialect,
    { rel: rows, q: pairs, s: pairs },
    [],
    [request("request", [], operations)],
  );
  const table = data.physicalTables[0];
  table.columns[2].nullable = true;
  table.rows.push({ c0: doc("null_" + seed), c1: tenant, c2: null });
  const source = `@database("${dialect === "pg" ? "postgres" : "sqlite"}") @profile("authorization")
@table("rel", c0:"text", c1:"text", c2:"text") declare rel(Document, Organization, User);
@table("q", c0:"text", c1:"text") declare q(Document, Organization);
@table("s", c0:"text", c1:"text") declare s(Document, Organization);
visible(d) if rel(d,o,u) and rel(d,o,v) and q(d,o) and s(d,o);
allow(u, "read", d) if rel(d,o,u) and rel(d,o,v) and q(d,o) and s(d,o);`;
  const bundle = parseScenarioPolicy(source, {
    seed: data.seed,
    physicalTables: data.physicalTables,
    requests: data.requests,
  });
  const assumptions = [
    "@data_invariant assume u = v if rel(d,o,u) and rel(d,o,v);",
    "@data_invariant assume q(d,o) if rel(d,o,u);",
    "@data_invariant assume s(d,o) if q(d,o);",
  ];
  return [bundle, assumptions];
}

export function forwardShowcases(dialect) {
  return showcases(dialect).map(([bundle, axiom]) => [bundle, [axiom]]);
}

function checkIndexes(telemetry, tables, dialect) {
  const names = new Set(tables.map((t) => t.tableName));
  let indexed = 0;
  if (dialect === "pg") {
    function visit(node) {
      if (names.has(node["Relation Name"])) {
        assert.match(node["Node Type"], /^(Index Only Scan|Index Scan|Bitmap Heap Scan)$/);
        assert.ok(node["Index Cond"] || node["Recheck Cond"], JSON.stringify(node));
        indexed++;
      }
      for (const child of node.Plans ?? []) visit(child);
    }
    visit(telemetry.explain[0].Plan);
  } else {
    for (const { detail } of telemetry.explain) {
      const match = /^(SCAN|SEARCH) (?:TABLE )?([^ ]+)/.exec(detail);
      if (!match || ![...names].some((name) => match[2].startsWith("rel_" + name + "_"))) continue;
      assert.match(detail, /^SEARCH .* USING (?:COVERING )?INDEX .*\(c0=\?\)/);
      indexed++;
    }
  }
  assert.ok(indexed, JSON.stringify(telemetry.explain));
  return indexed;
}

async function distinctCases(worker, dialect, snapshots) {
  const link = variable("l", "User");
  const assumption =
    '@data_invariant("One link per document") unique_link: assume a = b if link(a,d) and link(b,d);';
  const cases = [
    [
      "distinct-elide",
      true,
      true,
      [
        [user("a"), doc("a")],
        [user("b"), doc("b")],
      ],
    ],
    [
      "duplicate-rows",
      false,
      true,
      [
        [user("a"), doc("a")],
        [user("a"), doc("a")],
      ],
    ],
    [
      "undetermined-key",
      true,
      false,
      [
        [user("a"), doc("a")],
        [user("b"), doc("a")],
      ],
    ],
  ];
  for (const [label, keyed, active, rows] of cases) {
    const bundle = fixture(
      label,
      dialect,
      { document: [[doc("a")], [doc("b")]], link: rows },
      [[visible, atom("document", d), atom("link", link, d)]],
      [
        request(
          "lookup",
          [],
          [
            query("visible", "visible", { free: "d" }),
            {
              id: "proof",
              kind: "prove",
              predicate: "visible",
              terms: [doc("a")],
            },
          ],
        ),
      ],
    );
    bundle.physicalTables[1].indexes.push({ name: "link_doc", method: "btree", columns: ["c1"] });
    bundle.renderedPolicyVd = bundle.renderedPolicyVd
      .replace("declare document(", '@primary_key("c0") declare document(')
      .replace("declare link(", keyed ? '@primary_key("c0") declare link(' : "declare link(");
    const result = await compare(worker, bundle, active ? [assumption] : []);
    const [queryResult] = result.active[0].operations;
    const { compiledSql, optimizations, paramCount, rowCount } = queryResult.telemetry;
    assert.equal(rowCount, queryResult.result.tuples.length, label);
    assert.equal(compiledSql.includes("SELECT DISTINCT"), label !== "distinct-elide", label);
    assert.equal(
      optimizations.some((event) => event.kind === "distinct_elide"),
      label === "distinct-elide",
    );
    if (label === "distinct-elide") {
      assert.match(result.plain[0].operations[0].telemetry.compiledSql, /SELECT DISTINCT/);
      assert.deepEqual(optimizations[0].assumption, {
        id: "unique_link",
        label: "unique_link",
        rationale: "One link per document",
        rule: "assume a = b if link(a, d) and link(b, d)",
      });
    }
    snapshots.push("-- " + label + " | params: " + paramCount + "\n" + compiledSql);
  }
}

async function sqlSuite(worker, { dialect, update }) {
  const metrics = {},
    snapshots = [];
  for (const [bundle, axiom] of showcases(dialect)) {
    const { plain, active } = await compare(worker, bundle, [axiom]);
    for (const [i, r] of active.entries()) {
      const label = bundle.seed === "tenant" ? r.id : bundle.seed;
      const before = plain[i].operations[0].telemetry,
        after = r.operations[0].telemetry;
      const [base] = before.sql,
        [sql] = after.sql;
      if (label === "partial") assert.deepEqual(r.operations[0].result.values, []);
      if (label === "deny") assert.deepEqual(r.operations[0].result.values, [doc("a")]);
      const count = (s, re) => s.match(re)?.length ?? 0;
      const bytes = [base, sql].map((s) => Buffer.byteLength(s));
      const references = [base, sql].map((s) => count(s, /\bFROM "|\bJOIN "/g));
      const unions = [base, sql].map((s) => count(s, /\bUNION\b/g));
      const indexed = [before, after].map((plan) =>
        checkIndexes(plan, bundle.physicalTables, dialect),
      );
      assert.deepEqual(indexed, references, label);
      metrics[label] = { bytes, references, unions, indexed };
      if (["absent", "partial"].includes(label)) assert.equal(sql, base, label);
      else assert.ok(bytes[1] < bytes[0], label);
      if (label === "self-join")
        assert.deepEqual(
          [base, sql].map((s) => count(s, /"doc_org"/g)),
          [2, 1],
        );
      if (label === "deny" || label === "partial") {
        assert.match(base, /EXCEPT|NOT EXISTS/);
        if (label === "deny") assert.doesNotMatch(sql, /EXCEPT|NOT EXISTS/);
      }
      if (label === "implication") {
        assert.match(base, /OR EXISTS/);
        assert.doesNotMatch(sql, /OR EXISTS/);
        assert.doesNotMatch(sql, /\bJOIN\b/);
        assert.ok(after.optimizations.some((e) => e.kind === "tgd_elide"));
        assert.ok(after.optimizations.some((e) => e.kind === "union_subsume"));
      }
      if (label === "present" || label === "absent") {
        const scan = /unnest\(|json_each\(/;
        assert.match(base, scan);
        if (label === "present") assert.doesNotMatch(sql, scan);
        else assert.match(sql, scan);
      }
      snapshots.push("-- " + label + " | params: " + after.paramCount + "\n" + sql);
    }
  }
  await distinctCases(worker, dialect, snapshots);
  const path = new URL("./sql-snapshots/" + dialect + "/data-invariants.sql", import.meta.url);
  const content = snapshots.join("\n\n") + "\n";
  if (update) writeFileSync(path, content);
  assert.equal(readFileSync(path, "utf8"), content);
  return metrics;
}

// Mine only dependencies that hold on the projected fixture rows. Keep the
// original scenario policy and operations: rendering the normalized bundle
// can rename overloaded predicates and change the scenario being tested.
async function scenarioSuite(worker, dialect) {
  const selected = new Set([
    "document-sharing",
    "folder-access",
    "invoice-approval",
    "permission-delegation",
    "separation-of-duties",
  ]);
  const summary = {};
  for (const bundle of scenarios(dialect).filter((b) => selected.has(b.seed))) {
    const source = bundle.renderedPolicyVd;
    const counts = bundle.requests.map((r) => r.operations.length);
    const assumptions = mine(bundle);
    bundle.renderedPolicyVd = source;
    for (const [i, request] of bundle.requests.entries()) request.operations.length = counts[i];
    const { plain, active } = await compare(worker, bundle, assumptions);
    let rewritten = 0;
    for (const [i, request] of bundle.requests.entries())
      for (const [j] of request.operations.entries())
        if (
          plain[i].operations[j].telemetry.compiledSql !==
          active[i].operations[j].telemetry.compiledSql
        )
          rewritten++;
    assert.ok(rewritten, bundle.seed + " did not rewrite an original operation");
    summary[bundle.seed] = { assumptions: assumptions.length, rewritten };
  }
  assert.equal(Object.keys(summary).length, selected.size);
  return summary;
}

async function stress(worker, dialect) {
  // Two tenants disagree on access to the documents. The key keeps the
  // dependency valid even when the request contains both tenants.
  const fact = (id, tenantId) => ({ predicate: "scope", terms: [doc(id), org(tenantId)] });
  const facts = [
    [],
    [fact("a", "one")],
    [fact("a", "two")],
    [fact("a", "two"), fact("b", "one")],
    [],
  ];
  const requests = facts.map((contextFacts, i) =>
    request("step_" + i, contextFacts, [query("visible", "visible", { free: "d" })]),
  );
  const bundle = fixture(
    "session",
    dialect,
    { doc_org: docRows },
    [[visible, docs, atom("scope", d, o), atom("scope", d, t)]],
    requests,
  );
  bundle.declarations.predicates.push({
    name: "scope",
    kind: "fact",
    argTypes: ["Document", "Organization"],
    acceptContext: true,
  });
  bundle.renderedPolicyVd = renderPolicyVd(bundle);
  const { active } = await compare(worker, bundle, [
    "@data_invariant assume o = t if scope(d,o) and scope(d,t);",
  ]);
  const results = active.map((r) => r.operations[0]);
  assert.deepEqual(
    results.map((r) => r.result.tuples),
    [[], [[doc("a")]], [], [[doc("b")]], []],
  );
  assert.deepEqual(
    results.map((r) => r.telemetry.optimizations.some((e) => e.kind === "self_join_elide")),
    [false, true, true, true, false],
  );
  assert.deepEqual(
    results.map((r) => r.telemetry.cacheHit),
    [false, false, true, false, true],
  );
  return results.map((r) => r.result.tuples.length);
}

async function chaseCase(worker, dialect) {
  const rows = [
    [doc("a"), org("one"), user("a")],
    [doc("b"), org("one"), user("b")],
  ];
  const pairs = [
    [doc("a"), org("one")],
    [doc("b"), org("one")],
  ];
  const data = fixture(
    "chase",
    dialect,
    { rel: rows, q: pairs, s: pairs, bad: [[org("two")]] },
    [],
    [request("lookup", [], [query("visible", "visible", { free: "d" })])],
  );
  const source = `@database("${dialect === "pg" ? "postgres" : "sqlite"}")
const $excluded = Organization:two;
@table("rel", c0:"text", c1:"text", c2:"text") declare rel(Document, Organization, User);
@table("q", c0:"text", c1:"text") declare q(Document, Organization);
@table("s", c0:"text", c1:"text") declare s(Document, Organization);
@table("bad", c0:"text") declare bad(Organization);
visible(d) if rel(d,o,u) and rel(d,o,v) and q(d,o) and s(d,o) and bad(o);
visible(d) if rel(d,o,u) and rel(d,o,v) and q(d,o) and s(d,o) and o != $excluded;`;
  const bundle = parseScenarioPolicy(source, {
    seed: data.seed,
    physicalTables: data.physicalTables,
    requests: data.requests,
  });
  const { plain, active } = await compare(worker, bundle, [
    "@data_invariant assume u = v if rel(d,o,u) and rel(d,o,v);",
    "@data_invariant assume q(d,o) if rel(d,o,u);",
    "@data_invariant assume s(d,o) if q(d,o);",
    "@data_invariant assume not (s(d,o) and bad(o));",
  ]);
  const before = plain[0].operations[0].telemetry,
    after = active[0].operations[0].telemetry;
  assert.notEqual(before.compiledSql, after.compiledSql);
  for (const kind of ["egd_unify", "tgd_elide", "branch_cull"])
    assert.ok(
      after.optimizations.some((event) => event.kind === kind),
      kind,
    );
  assert.deepEqual(active[0].operations[0].result.tuples, [[doc("a")], [doc("b")]]);
}

async function mixedDenyCase(worker, dialect) {
  const ops = [
    { id: "auth", kind: "authorize", actor: user("a"), action: "read", resource: doc("a") },
    { id: "enum", kind: "enumerate", actor: user("a"), action: "read", resourceType: "Document" },
    {
      id: "filter",
      kind: "filter",
      actor: user("a"),
      action: "read",
      candidates: [doc("a"), doc("b")],
    },
    { id: "proof", kind: "prove", predicate: "staff", terms: [user("a")] },
  ];
  const data = fixture(
    "mixed-deny",
    dialect,
    { admin: [[user("a")]], contractor: [[user("b")]], blocked: [[doc("a")]], doc_org: docRows },
    [],
    [request("lookup", [], ops)],
  );
  const source = `@database("${dialect === "pg" ? "postgres" : "sqlite"}") @profile("authorization")
@table("admin", c0:"text") declare admin(User);
@table("contractor", c0:"text") declare contractor(User);
@table("blocked", c0:"text") declare blocked(Document);
@table("doc_org", c0:"text", c1:"text") declare doc_org(Document, Organization);
staff(u) if admin(u);
allow(u, "read", d) if staff(u) and doc_org(d,o);
deny(u, "read", d) if contractor(u) and doc_org(d,o);
deny(u, "read", d) if admin(u) and blocked(d);`;
  const bundle = parseScenarioPolicy(source, {
    seed: data.seed,
    physicalTables: data.physicalTables,
    requests: data.requests,
  });
  const { plain, active } = await compare(worker, bundle, [
    "@data_invariant assume not (admin(u) and contractor(u));",
  ]);
  for (const [i, op] of active[0].operations.entries()) {
    if (op.id === "proof") continue;
    assert.notEqual(plain[0].operations[i].telemetry.compiledSql, op.telemetry.compiledSql, op.id);
    assert.ok(
      op.telemetry.optimizations.some((e) => e.kind === "deny_prune"),
      op.id,
    );
    assert.doesNotMatch(op.telemetry.compiledSql, /contractor/);
    assert.match(op.telemetry.compiledSql, /blocked/);
  }
}

async function nullableCase(worker, dialect) {
  const data = fixture(
    "nullable",
    dialect,
    { doc_org: docRows, blocked: [[doc("b")]] },
    [],
    [request("lookup", [], [query("visible", "visible", { free: "d" })])],
  );
  const table = data.physicalTables.find((t) => t.tableName === "doc_org");
  table.columns[1].nullable = true;
  table.rows.push({ c0: doc("null"), c1: null });
  const source = `@database("${dialect === "pg" ? "postgres" : "sqlite"}")
@table("doc_org", c0:"text", c1:"text") @where(c1 != "two") declare doc_org(Document, Organization);
@table("doc_org", c0:"text") declare known(Document);
@table("blocked", c0:"text") declare blocked(Document);
visible(d) if doc_org(d,o) and doc_org(d,t) and known(d) and not blocked(d) and o != Organization:two;`;
  const bundle = parseScenarioPolicy(source, {
    seed: data.seed,
    physicalTables: data.physicalTables,
    requests: data.requests,
  });
  const { plain, active } = await compare(worker, bundle, [
    "@data_invariant assume o = t if doc_org(d,o) and doc_org(d,t);",
    "@data_invariant assume known(d) if doc_org(d,o);",
  ]);
  const before = plain[0].operations[0].telemetry,
    after = active[0].operations[0].telemetry;
  assert.notEqual(before.compiledSql, after.compiledSql);
  assert.ok(after.optimizations.some((e) => e.kind === "egd_unify"));
  assert.ok(after.optimizations.some((e) => e.kind === "tgd_elide"));
  assert.deepEqual(active[0].operations[0].result.tuples, [[doc("a")]]);
}

async function choiceCase(worker, dialect) {
  const data = fixture(
    "choice",
    dialect,
    { doc_org: docRows },
    [],
    [request("lookup", [], [query("visible", "visible", { free: "d" })])],
  );
  const source = `@database("${dialect === "pg" ? "postgres" : "sqlite"}")
@table("doc_org", c0:"text", c1:"text") declare doc_org(Document, Organization);
visible(d) if doc_org(d,o) and doc_org(d,t) and (t = Organization:one or t = Organization:two);`;
  const bundle = parseScenarioPolicy(source, {
    seed: data.seed,
    physicalTables: data.physicalTables,
    requests: data.requests,
  });
  const { plain, active } = await compare(worker, bundle, [
    "@data_invariant assume o = t if doc_org(d,o) and doc_org(d,t);",
  ]);
  assert.notEqual(
    plain[0].operations[0].telemetry.compiledSql,
    active[0].operations[0].telemetry.compiledSql,
  );
  assert.deepEqual(active[0].operations[0].result.tuples, [[doc("a")], [doc("b")]]);
}

async function independentContexts(worker, dialect) {
  const fact = (predicate, id) => ({ predicate, terms: [doc(id), org("one")] });
  const states = [
    [],
    [fact("scope_a", "a")],
    [fact("scope_a", "a"), fact("scope_b", "a")],
    [fact("scope_a", "a"), fact("scope_a", "b"), fact("scope_b", "a")],
    [fact("scope_b", "a")],
    [fact("scope_a", "a")],
  ];
  const bundle = fixture(
    "independent-contexts",
    dialect,
    { doc_org: docRows },
    [
      [
        visible,
        docs,
        atom("scope_a", d, o),
        atom("scope_a", d, t),
        atom("scope_b", d, o),
        atom("scope_b", d, t),
      ],
    ],
    states.map((facts, i) =>
      request("step_" + i, facts, [query("visible", "visible", { free: "d" })]),
    ),
  );
  for (const name of ["scope_a", "scope_b"])
    bundle.declarations.predicates.push({
      name,
      kind: "fact",
      argTypes: ["Document", "Organization"],
      acceptContext: true,
    });
  bundle.renderedPolicyVd = renderPolicyVd(bundle);
  const assumptions = ["scope_a", "scope_b"].map(
    (name) => `@data_invariant assume o = t if ${name}(d,o) and ${name}(d,t);`,
  );
  const { active } = await compare(worker, bundle, assumptions);
  const results = active.map((r) => r.operations[0]);
  assert.deepEqual(
    results.map((r) => r.result.tuples),
    [[], [], [[doc("a")]], [[doc("a")]], [], []],
  );
  assert.deepEqual(
    results.map((r) => r.telemetry.cacheHit),
    [false, false, false, false, false, true],
  );
  return results.map((r) => r.result.tuples.length);
}

async function chaseProofCases(worker, dialect) {
  const actor = user("a");
  const rows = { p: [[actor]], q: [[actor]], r: [[user("b")]], extra: [[actor]] };
  const p = atom("p", u),
    q = atom("q", u),
    r = atom("r", u);
  const bridge = "@data_invariant bridge: assume q(u) if p(u);";
  const unused = "@data_invariant unused: assume extra(u) if p(u);";
  const prove = {
    id: "proof",
    kind: "prove",
    predicate: "authorize",
    terms: [actor, read, doc("a")],
  };
  for (const [kind, body, premise] of [
    ["branch_cull", [p, r], "q(u)"],
    ["deny_prune", [r], "q(u)"],
    ["branch_cull", [p, r], "q(_)"],
    ["deny_prune", [r], "q(_)"],
  ]) {
    const assumptions = [bridge, unused, `@data_invariant ban: assume not (${premise} and r(u));`];
    const bundle = fixture(
      kind,
      dialect,
      rows,
      [
        [atom("allow", u, constant(read), constant(doc("a"))), p],
        [atom("deny", u, constant(read), constant(doc("a"))), ...body],
      ],
      [request("decision", [], [prove])],
    );
    const [result] = await worker.evaluate({
      ...bundle,
      renderedPolicyVd: bundle.renderedPolicyVd + "\n" + assumptions.join("\n"),
    });
    const proof = result.operations[0];
    assert.equal(proof.result.value, true);
    verifyInvariantProof(
      bundle,
      bundle.requests[0],
      prove,
      proof.result,
      assumptions,
      proof.telemetry,
    );
    assert.ok(proof.telemetry.optimizations.some((e) => e.kind === kind && e.predicate === "deny"));
    assert.deepEqual(
      proof.result.assumptions.map((a) => a.id),
      ["bridge", "ban"],
      kind + " " + premise,
    );
  }
  for (const [body, premise] of [
    [[p, q, r], "q(u)"],
    [[p, r, q], "q(u)"],
    [[p, r], "p(u) and q(_)"],
  ]) {
    const bundle = fixture(
      "chain-order",
      dialect,
      { ...rows, r: [[actor]] },
      [[atom("out", u), ...body]],
      [request("chain", [], [{ ...prove, predicate: "out", terms: [actor] }])],
    );
    const { active } = await compare(worker, bundle, [
      bridge,
      `@data_invariant next: assume r(u) if ${premise};`,
    ]);
    const witness = active[0].operations[0].result;
    assert.deepEqual(
      witness.steps.map((s) => s.predicate),
      ["p", "q", "r", "out"],
    );
    assert.deepEqual(
      witness.assumptions.map((a) => a.id),
      ["bridge", "next"],
    );
  }
}

async function proofCases(worker, dialect) {
  const actor = user("a"),
    resource = doc("a");
  const grant = atom("allow", u, constant(read), d);
  const rel = atom("rel", d, o, u);
  const q = atom("q", d, o);
  const auth = { id: "auth", kind: "authorize", actor, action: "read", resource };
  const prove = {
    id: "proof",
    kind: "prove",
    predicate: "authorize",
    terms: [actor, read, resource],
  };
  const assumptions = [
    '@data_invariant("Assignment scope") assigned: assume q(d,o) if rel(d,o,u);',
    "@data_invariant assume not (rel(d,o,u) and blocked(u));",
  ];
  const stale = fixture(
    "stale",
    dialect,
    {
      rel: [[resource, org("one"), actor]],
      q: [[resource, org("one")]],
      blocked: [[actor]],
    },
    [
      [grant, rel, q],
      [atom("deny", u, constant(read), constant(resource)), atom("blocked", u)],
    ],
    [request("access", [], [auth, prove])],
  );
  stale.physicalTables.find((t) => t.tableName === "q").rows = [];
  const [access] = await worker.evaluate({
    ...stale,
    renderedPolicyVd: stale.renderedPolicyVd + "\n" + assumptions.join("\n"),
  });
  for (const { result, telemetry } of access.operations) {
    assert.equal(result.value, true);
    assert.doesNotMatch(telemetry.compiledSql, /\b(?:FROM|JOIN) "(?:q|blocked)"/);
    assert.doesNotMatch(
      JSON.stringify(telemetry.explain),
      /"Relation Name":"(?:q|blocked)"|rel_(?:q|blocked)_/,
    );
  }
  const proof = access.operations[1];
  verifyInvariantProof(stale, stale.requests[0], prove, proof.result, assumptions, proof.telemetry);
  assert.deepEqual(
    proof.result.steps.map((s) => [s.predicate, s.assumedBy]),
    [
      ["rel", undefined],
      ["q", "assigned"],
      ["allow", undefined],
      ["authorize", undefined],
    ],
  );
  assert.deepEqual(
    proof.result.assumptions.map((a) => a.id),
    ["assigned", "#assume_2"],
  );

  const choices = fixture(
    "choices",
    dialect,
    {
      rel: [
        [resource, org("one"), actor],
        [doc("b"), org("one"), actor],
      ],
      q: docRows,
      doc_org: docRows,
      direct: [[resource, actor]],
      member: [[actor]],
      tenant: [[actor]],
    },
    [
      [grant, rel, q],
      [grant, atom("direct", d, u)],
      [grant, atom("member", u), atom("tenant", u), docs],
    ],
    [
      request(
        "choices",
        [],
        ["a", "b", "c"].map((id) => ({
          ...prove,
          id,
          terms: [actor, read, doc(id)],
        })),
      ),
    ],
  );
  const axiomsForChoices = [
    assumptions[0],
    "@data_invariant other: assume tenant(u) if member(u);",
  ];
  const [baseline] = await worker.evaluate(choices);
  const [active] = await worker.evaluate({
    ...choices,
    renderedPolicyVd: choices.renderedPolicyVd + "\n" + axiomsForChoices.join("\n"),
  });
  const [direct, inferred, miss] = active.operations.map(({ result, telemetry }, i) => {
    assert.equal(result.value, baseline.operations[i].result.value);
    verifyInvariantProof(
      choices,
      choices.requests[0],
      choices.requests[0].operations[i],
      result,
      axiomsForChoices,
      telemetry,
    );
    return result;
  });
  assert.ok(!("assumptions" in direct));
  assert.deepEqual(
    inferred.assumptions.map((a) => a.id),
    ["assigned"],
  );
  assert.deepEqual(miss, { kind: "proof", value: false, steps: [] });

  const comparison = fixture(
    "comparison",
    dialect,
    {
      admin: [[actor]],
      guest: [[user("b")]],
      banned: [[user("c")]],
    },
    [],
    [request("decision", [], [prove])],
  );
  comparison.renderedPolicyVd += `
    @data_invariant no_admin: assume not (admin(u) and banned(u));
    @data_invariant no_guest: assume not (guest(u) and banned(u));
    allow(u, "read", Document:a) if admin(u) and u != User:c;
    allow(u, "read", Document:a) if guest(u) and u != User:c;
    deny(u, "read", Document:a) if banned(u);`;
  const [decision] = await worker.evaluate(comparison);
  assert.deepEqual(decision.operations[0].result, {
    kind: "proof",
    value: true,
    steps: [],
    assumptions: [
      { id: "no_admin", label: "no_admin", rule: "assume not (admin(u) and banned(u))" },
    ],
  });

  const disjunction = fixture(
    "disjunction",
    dialect,
    {
      first: [[actor]],
      second: [[user("b")]],
      member: [[actor], [user("b")]],
    },
    [
      [atom("staff", u), atom("first", u), atom("member", u)],
      [atom("staff", u), atom("second", u), atom("member", u)],
    ],
    [
      request(
        "branches",
        [],
        ["a", "b"].map((id) => ({
          id,
          kind: "prove",
          predicate: "staff",
          terms: [user(id)],
        })),
      ),
    ],
  );
  const branches = await compare(worker, disjunction, [
    '@data_invariant("") assume member(u) if first(u) or second(u);',
  ]);
  for (const { result } of branches.active[0].operations) {
    assert.deepEqual(result.assumptions, [
      { id: "#assume_1", rule: "assume member(u) if first(u) or second(u)" },
    ]);
    assert.equal(result.steps[1].assumedBy, "#assume_1");
  }

  const context = fixture(
    "context-proof",
    dialect,
    { doc_org: docRows, rls_tenant: null },
    [[visible, docs, atom("rls_tenant", o)]],
    [request("present", [tenant("one")], [{ ...prove, predicate: "visible", terms: [resource] }])],
  );
  const pinned = await compare(worker, context, [pin]);
  const result = pinned.active[0].operations[0].result;
  assert.deepEqual(
    result.steps.map((s) => [s.predicate, s.assumedBy]),
    [
      ["doc_org", undefined],
      ["rls_tenant", "#assume_1"],
      ["visible", undefined],
    ],
  );
  const [chain, axioms] = forwardCase(dialect, "proof");
  const forward = await compare(worker, chain, axioms);
  const steps = forward.active[0].operations.find((op) => op.id === "prove").result;
  assert.deepEqual(
    steps.steps.map((s) => [s.predicate, s.assumedBy]),
    [
      ["rel", undefined],
      ["q", "#assume_2"],
      ["s", "#assume_3"],
      ["visible", undefined],
    ],
  );
  assert.deepEqual(
    steps.assumptions.map((a) => a.id),
    ["#assume_1", "#assume_2", "#assume_3"],
  );
}

async function decisionProofs(worker, dialect) {
  const two = { kind: "int", value: "2" };
  const bundle = fixture(
    "decision",
    dialect,
    { a: [[two]], b: [[two]] },
    [],
    [request("decision", [], [{ id: "t", kind: "prove", predicate: "t", terms: [two] }])],
  );
  const tables = bundle.renderedPolicyVd;
  const prove = async (rules) => {
    const [response] = await worker.evaluate({ ...bundle, renderedPolicyVd: tables + rules });
    return response.operations[0].result;
  };
  for (const invariant of ["", "@data_invariant assume a(x) if a(x) and b(x);"]) {
    const result = await prove(
      invariant +
        `
      h(x) if a(x) and b(x);
      t(x) if h(x);
      t(x) if a(x);
      t(x) if b(x) and x != 0;`,
    );
    assert.deepEqual(result.steps, [
      { predicate: "a", terms: [two] },
      { predicate: "t", terms: [two] },
    ]);
  }

  const fallback = await prove(`
    @data_invariant assume a(x) if b(x);
    @data_invariant assume b(x) if a(x);
    t(x) if b(x) and a(x) and x != 0;
    t(x) if a(x) and b(x) and x != 0;`);
  assert.deepEqual(fallback.steps, []);
  assert.deepEqual(
    fallback.assumptions.map(({ id }) => id),
    ["#assume_1"],
  );
}

async function recursiveDecisionProofs(worker, dialect) {
  const int = (value) => ({ kind: "int", value: String(value) });
  const edges = [
    [int(1), int(2)],
    [int(2), int(3)],
  ];
  const bundle = fixture(
    "recursive-decision",
    dialect,
    {
      p: [[int(1)]],
      edge: edges,
      q: edges,
    },
    [],
    [
      request(
        "walk",
        [],
        [1, 2, 3].map((value) => ({
          id: String(value),
          kind: "prove",
          predicate: "r",
          terms: [int(value)],
        })),
      ),
    ],
  );
  bundle.physicalTables.find((table) => table.tableName === "q").rows = [];
  bundle.renderedPolicyVd = `
    @table("p", c0: "${integerType(dialect)}") declare p(int);
    @table("edge", c0: "${integerType(dialect)}", c1: "${integerType(dialect)}") declare edge(int, int);
    @table("q", c0: "${integerType(dialect)}", c1: "${integerType(dialect)}") declare q(int, int);
    @data_invariant implied: assume q(x, y) if edge(x, y);
    r(x) if p(x) and x != 0;`;
  const seed = { kind: "proof", value: true, steps: [] };
  const step = {
    ...seed,
    assumptions: [{ id: "implied", label: "implied", rule: "assume q(x, y) if edge(x, y)" }],
  };
  for (const rules of [
    "r(y) if r(x) and edge(x, y) and q(x, y);",
    "s(y) if r(x) and edge(x, y) and q(x, y); r(y) if s(y);",
  ]) {
    const [walk] = await worker.evaluate({
      ...bundle,
      renderedPolicyVd: bundle.renderedPolicyVd + rules,
    });
    assert.deepEqual(
      walk.operations.map(({ result }) => result),
      [seed, step, step],
    );
  }
}

async function auditCases(worker, dialect) {
  const integer = (value) => ({ kind: "int", value: String(value) });
  const cases = {
    equality: "x = y if pair(x,y)",
    ordered: "x <= y if pair(x,y)",
    disjoint: "not (p(x) and blocked(x))",
    conditional: "not blocked(x) if p(x)",
    required: "q(x) if p(x)",
    wildcard: "pair(x,_) if p(x)",
    either: "q(x) if p(x) or extra(x)",
    overloaded: "not forbidden(x)",
    scoped: "o = t if doc_org(d,o) and rls_tenant(t)",
  };
  const operations = Object.keys(cases).map((id) => ({
    id,
    kind: "auditInvariant",
    invariantId: id,
  }));
  const results = [];
  for (const violating of [false, true]) {
    const data = fixture(
      "audits",
      dialect,
      {
        p: [
          [integer(1), integer(1)],
          [integer(3), integer(0)],
        ],
        more: [[integer(2)]],
        extra: [[integer(4)]],
        q: [[integer(1)], [integer(2)], [integer(4)]],
        pair: [
          [integer(1), integer(1)],
          [integer(2), integer(2)],
        ],
        blocked: [[integer(3)]],
        names: [[{ kind: "string", value: "bad" }]],
        doc_org: docRows,
        rls_tenant: null,
      },
      [],
      [
        request(
          "tables",
          [],
          operations.filter((op) => op.id !== "scoped"),
        ),
        request(
          "tenant",
          [tenant("one")],
          operations.filter((op) => op.id === "scoped"),
        ),
      ],
    );
    const table = (name) => data.physicalTables.find((t) => t.tableName === name);
    table("p").columns[0].nullable = true;
    table("p").rows.push({ c0: null, c1: integer(1) });
    table("pair").columns[1].nullable = true;
    table("pair").rows.push({ c0: integer(2), c1: null });
    table("names").columns[0].nullable = true;
    table("names").rows = [{ c0: violating ? { kind: "string", value: "bad" } : null }];
    if (violating) {
      table("q").rows = [];
      table("pair").rows = [
        { c0: integer(1), c1: integer(0) },
        { c0: integer(2), c1: null },
      ];
      table("blocked").rows.push({ c0: integer(1) }, { c0: integer(2) });
      table("doc_org").rows.push(
        { c0: doc("c"), c1: org("two") },
        { c0: doc("d"), c1: org("two") },
      );
    }
    data.renderedPolicyVd = `
      @table("p",c0:"bigint") @where(c1 == 1) declare p(int);
      @table("more",c0:"bigint") declare p(int);
      @table("extra",c0:"bigint") declare extra(int);
      @table("q",c0:"bigint") declare q(int);
      @table("pair",c0:"bigint",c1:"bigint") declare pair(int,int);
      @table("blocked",c0:"bigint") declare blocked(int);
      @table("names",c0:"text") declare forbidden(string);
      @table("blocked",c0:"bigint") @where(c0 == 99) declare forbidden(int);
      @table("doc_org",c0:"text",c1:"text") declare doc_org(Document,Organization);
      @context declare rls_tenant(Organization);
      ${Object.entries(cases)
        .map(([id, body]) => `@data_invariant ${id}: assume ${body};`)
        .join("\n")}`;
    const responses = await worker.evaluate(data);
    for (const { id, result, telemetry } of responses.flatMap((r) => r.operations)) {
      assert.deepEqual(result, { kind: "tuples", tuples: violating ? [[]] : [] }, id);
      assert.equal(telemetry.rowCount, Number(violating), id);
      assert.match(telemetry.compiledSql, /LIMIT 1$/);
      assert.deepEqual(telemetry.optimizations, []);
      if (id === "scoped") assert.equal(telemetry.paramCount, 1);
      if (id === "wildcard" && !violating) {
        assert.match(JSON.stringify(telemetry.explain), /pair_key/);
      }
      results.push(telemetry.rowCount);
    }
  }
  return { checks: results.length, violations: results.reduce((sum, count) => sum + count, 0) };
}

export async function runInvariants(options) {
  const { compilerPath, dialect, postgresUrl, fuzz, seeds } = options;
  const worker = new BundleWorker(process.execPath, [
    fileURLToPath(new URL("./worker.mjs", import.meta.url)),
    "--stdio",
    "--invariants",
    "--compiler",
    compilerPath,
    "--dialect",
    dialect,
    ...(postgresUrl ? ["--postgres-url", postgresUrl] : []),
  ]);
  try {
    if (fuzz)
      return {
        session: await stress(worker, dialect),
        independentContexts: await independentContexts(worker, dialect),
        ...(await fuzzInvariants(worker, dialect, seeds)),
      };
    await chaseProofCases(worker, dialect);
    await proofCases(worker, dialect);
    await decisionProofs(worker, dialect);
    await recursiveDecisionProofs(worker, dialect);
    await choiceCase(worker, dialect);
    await nullableCase(worker, dialect);
    await mixedDenyCase(worker, dialect);
    await chaseCase(worker, dialect);
    return {
      audits: await auditCases(worker, dialect),
      z3: await verifyInvariants(options),
      sql: await sqlSuite(worker, options),
      scenarios: await scenarioSuite(worker, dialect),
    };
  } finally {
    await worker.close();
  }
}
