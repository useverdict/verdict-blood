import { test } from "node:test";
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { mkdtemp, writeFile, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const v = (id) => ({ kind: "identity", entityType: "Document", id });
test("executes and decodes SQLite plans with telemetry", async () => {
  const dir = await mkdtemp(join(tmpdir(), "blood-mock-"));
  try {
    const mock = join(dir, "compiler.mjs");
    await writeFile(
      mock,
      `#!/usr/bin/env node
import {createInterface} from 'node:readline';
function assertRow(row) {
 if(row.vertex!==null || row.premises!=='[["p","int","9223372036854775807"]]') throw Error('unexpected proof rows');
}
for await (const line of createInterface({input:process.stdin})) {
 const r=JSON.parse(line); let x={id:r.id,ok:true};
 if(r.op==='compile' && r.operation.kind!=='prove') {
   if (r.operation.id === 'sql.exists' && r.operation.kind !== 'sql.isAuthorized') throw Error('exists translation failed');
   if (r.operation.id === 'sql.enumerate' && r.operation.kind !== 'sql.authorizedIds') throw Error('enumerate translation failed');
   if (['correlated', 'paired'].includes(r.operation.id) && r.operation.kind !== 'sql.isAuthorized') throw Error('predicate translation failed');
   const plans={
     authorize:{sql:'SELECT EXISTS(SELECT 1 FROM docs WHERE id = ?1) AS allowed',params:[{kind:'text',value:'a'}],resultKind:'boolean'},
     query:{sql:'SELECT id AS v0 FROM docs',resultKind:'tuples',resultTypes:['Document']},
     integers:{
       sql:'SELECT n AS v0 FROM numbers WHERE n = ?1 UNION ALL SELECT ?2 WHERE ?3 AND ?4 IN (SELECT value FROM json_each(?5))',
       params:[{kind:'int8',value:'9223372036854775807'},{kind:'int4',value:'-10'},{kind:'bool',value:true},{kind:'text',value:'a'},{kind:'json',value:'["a"]'}],
       resultKind:'tuples',resultTypes:['int']
     },
     'sql.exists':{sql:'c.id IN (SELECT id FROM docs)',resultKind:'predicate',resultTypes:['Document']},
     correlated:{sql:'EXISTS (SELECT 1 FROM docs WHERE id = c.id)',resultKind:'predicate',resultTypes:['Document']},
     paired:{sql:'c.actor = ?1 AND EXISTS (SELECT 1 FROM docs WHERE id = c.doc) AS allowed',params:[{kind:'text',value:'u'}],resultKind:'predicate'},
     'sql.enumerate':{sql:'SELECT id AS v0 FROM docs WHERE id IN (SELECT value FROM json_each(?1))',params:[{kind:'json',value:'["a","b"]'}],resultKind:'values',resultTypes:['Document']}
   };
   Object.assign(x, plans[r.operation.id] ?? {sql:'SELECT id AS v0 FROM docs',resultKind:'values',resultTypes:['Document']});
 } else if(r.op==='decodeProof') {
   const yes=r.rows.length>0;
   if(yes) assertRow(r.rows[0]);
   const steps=yes?[{predicate:'p',terms:[{kind:'int',value:'9223372036854775807'}]}]:[];
   x.result={kind:'proof',value:yes,steps};
 } else if(r.operation?.kind==='prove') {
   const yes=r.operation.predicate==='p';
   Object.assign(x,{sql:"SELECT NULL AS vertex, '[[\\"p\\",\\"int\\",\\"9223372036854775807\\"]]' AS premises WHERE "+Number(yes),params:[],resultKind:'proofEdges'});
 }
 console.log(JSON.stringify(x));
}`,
      { mode: 0o755 },
    );
    const kinds = [
      "authorize",
      "enumerate",
      "filter",
      "query",
      "sql.exists",
      "sql.enumerate",
      "integers",
    ];
    const operations = kinds.map((kind) => ({
      id: kind,
      kind,
      candidates: [v("b"), v("a"), v("b")],
      candidateDomain: [{ ...v("a"), entityType: "User" }, v("a"), v("z")],
      resourceType: "Document",
      args: [{ free: "x", typeName: "Document" }],
    }));
    const user = { kind: "identity", entityType: "User", id: "u" };
    operations.push(
      { ...operations[4], id: "correlated", correlated: true },
      {
        id: "paired",
        kind: "sql.exists",
        actorColumn: "actor",
        resourceColumn: "doc",
        pairs: [
          [user, v("a")],
          [user, v("z")],
        ],
      },
    );
    const fact = { predicate: "p", terms: [{ kind: "int", value: "9223372036854775807" }] };
    operations.push(
      { id: "yes", kind: "prove", ...fact },
      { id: "no", kind: "prove", predicate: "q", terms: fact.terms },
    );
    const bundle = {
      seed: "s",
      renderedPolicyVd: "",
      declarations: { predicates: [] },
      groundFacts: [],
      physicalTables: [
        {
          tableName: "docs",
          columns: [{ name: "id", sqlType: "text", nullable: false }],
          indexes: [{ name: "idx_docs", method: "btree", columns: ["id"] }],
          rows: [{ id: v("b") }, { id: v("a") }],
        },
      ],
      requests: [{ id: "r", runtimeBindings: {}, contextFacts: [], operations }],
    };
    bundle.physicalTables.push({
      tableName: "numbers",
      columns: [{ name: "n", sqlType: "integer", nullable: false }],
      rows: [{ n: { kind: "int", value: "9223372036854775807" } }],
    });
    const env = { ...process.env };
    delete env.NODE_TEST_CONTEXT;
    const workerPath = fileURLToPath(new URL("./worker.mjs", import.meta.url));
    const child = spawn(
      process.execPath,
      [workerPath, "--stdio", "--dialect", "sqlite", "--compiler", mock],
      { env },
    );
    let out = "",
      err = "";
    child.stdout.on("data", (x) => (out += x));
    child.stderr.on("data", (x) => (err += x));
    child.stdin.end(JSON.stringify({ id: "x", bundle }) + "\n");
    const code = await new Promise((resolve) => child.on("close", resolve));
    assert.equal(code, 0, err);
    assert.ok(out, `empty stdout; stderr: ${err}`);
    const response = JSON.parse(out);
    assert.equal(response.ok, true, JSON.stringify(response));
    const ops = response.requests[0].operations;
    assert.deepEqual(
      ops.slice(0, 7).map((x) => x.result),
      [
        { kind: "boolean", value: true },
        { kind: "values", values: [v("a"), v("b")] },
        { kind: "values", values: [v("b"), v("a"), v("b")] },
        { kind: "tuples", tuples: [[v("a")], [v("b")]] },
        { kind: "values", values: [v("a")] },
        { kind: "values", values: [v("a"), v("b")] },
        {
          kind: "tuples",
          tuples: [
            [{ kind: "int", value: "-10" }],
            [{ kind: "int", value: "9223372036854775807" }],
          ],
        },
      ],
    );
    assert.deepEqual(ops[7].result, ops[4].result);
    assert.deepEqual(ops[8].result, {
      kind: "tuples",
      tuples: [
        [user, v("a"), { kind: "bool", value: true }],
        [user, v("z"), { kind: "bool", value: false }],
      ],
    });
    assert.match(
      ops[0].telemetry.explain.map((r) => r.detail).join(" "),
      /SEARCH docs USING COVERING INDEX idx_docs/,
    );
    assert.deepEqual(
      ops.slice(-2).map((x) => x.result),
      [
        { kind: "proof", value: true, steps: [fact] },
        { kind: "proof", value: false, steps: [] },
      ],
    );
    for (const x of ops) {
      assert.equal(x.telemetry.sql.length, 1);
      assert.ok(x.telemetry.explain.length);
      assert.equal(typeof x.telemetry.explain[0].detail, "string");
    }
  } finally {
    await rm(dir, { recursive: true, force: true });
  }
});

test("quality accepts flat lookups and ignores quoted text and recursive fences", async () => {
  const { analyzeSql } = await import("./quality.mjs");
  const sql = `SELECT EXISTS (
    SELECT 1 FROM memberships AS memberships
    WHERE memberships.actor = $1::text AND memberships.folder IS NOT NULL
  ) AS allowed /* OFFSET 0 AS a1 */`;
  const clean = analyzeSql(sql, { kind: "authorize", dialect: "pg" });
  assert.ok(Object.values(clean).every((value) => value === 0));
  const recursive = analyzeSql("WITH RECURSIVE walk AS (SELECT 1 LIMIT -1) SELECT * FROM walk", {
    dialect: "sqlite",
  });
  assert.equal(recursive.leafFences, 0);
});

test("quality counts nested filters, fences and opaque aliases by scope", async () => {
  const { analyzeSql } = await import("./quality.mjs");
  const sql = `SELECT DISTINCT 1 FROM (SELECT * FROM (SELECT a0.id AS v0 FROM docs AS a0 WHERE a0.id IS NOT NULL AND a0.id = ?1 AND 'read' = ?2 LIMIT -1) AS preva0 WHERE preva0.v0 = ?1) AS q`;
  const counts = analyzeSql(sql, { kind: "authorize", action: "read", dialect: "sqlite" });
  assert.deepEqual(counts, {
    leafFences: 1,
    redundantPredicates: 3,
    wrapperSelects: 1,
    nonRecursiveLaterals: 0,
    unnecessaryEscapeStrings: 0,
    unprunedBooleans: 1,
    opaqueAliases: 2,
    unformatted: 1,
  });
});

test("quality measures UTF-8 bytes and enforces both depth limits", async () => {
  const { depthAndBytes } = await import("./quality.mjs");
  const samples = ["query_0", "query_1"].map((id, i) => ({
    scenario: "indexed-memberships",
    id,
    sql: i ? "é" : "abc",
    maxSubqueryDepth: i + 2,
  }));
  assert.deepEqual(depthAndBytes(samples), {
    meanSqlBytes: 2.5,
    p95SqlBytes: 3,
    meanSubqueryDepth: 2.5,
    query_0: 2,
    query_1: 3,
    pass: false,
  });
});

test("quality follows projected binds and distinguishes separate slots", async () => {
  const { analyzeSql } = await import("./quality.mjs");
  const sql = `SELECT * FROM (
    SELECT $1::text AS c0, t.other AS c1 FROM things AS t
    WHERE t.id COLLATE "C" = $1::text AND t.other IS NOT NULL
  ) AS q WHERE q.c0 = $1 AND q.c1 = $1 AND E'read' COLLATE "C" = $2::text`;
  assert.equal(analyzeSql(sql, { dialect: "pg", action: "read" }).redundantPredicates, 2);
});

test("only the semi-join wrapper exempts its planner fence", async () => {
  const { analyzeSql } = await import("./quality.mjs");
  const sql =
    "EXISTS (SELECT 1 FROM (SELECT * FROM (SELECT id FROM docs LIMIT -1) AS d LIMIT -1) AS permitted)";
  assert.equal(
    analyzeSql(sql, { dialect: "sqlite", kind: "sql.exists", mode: "semi-join" }).leafFences,
    1,
  );
  assert.equal(
    analyzeSql(sql, { dialect: "sqlite", kind: "sql.exists", mode: "correlated" }).leafFences,
    2,
  );
});

test("fanout sums Actual Rows once per node, including fractional averages", async () => {
  const { actualRows } = await import("./quality.mjs");
  assert.equal(
    actualRows({ "Actual Rows": 1, Plans: [{ "Actual Rows": 2.5, "Actual Loops": 10 }] }),
    3.5,
  );
});

test("quality counts PG fences and aliases outside recursive CTEs", async () => {
  const { analyzeSql } = await import("./quality.mjs");
  const sql = `WITH RECURSIVE walk AS (
    SELECT child FROM parents AS preva2 OFFSET 0
  )
  SELECT * FROM walk AS q JOIN LATERAL (
    SELECT id FROM docs AS q OFFSET 0
  ) AS docs ON true`;
  const result = analyzeSql(sql, { dialect: "pg" });
  assert.equal(result.leafFences, 1);
  assert.equal(result.nonRecursiveLaterals, 0);
  assert.equal(result.opaqueAliases, 2);
  assert.equal(
    analyzeSql("SELECT * FROM docs JOIN LATERAL (SELECT 1) AS allowed ON true", { dialect: "pg" })
      .nonRecursiveLaterals,
    1,
  );
});

test("quality keeps same-named columns and sibling predicates independent", async () => {
  const { analyzeSql } = await import("./quality.mjs");
  const sql = `SELECT a.id FROM actors AS a JOIN docs AS d ON a.id = d.owner
    WHERE a.id = $1 AND d.id IS NOT NULL AND EXISTS (
      SELECT 1 FROM docs WHERE id IS NOT NULL
    ) AND 'read' = 'read'`;
  assert.equal(analyzeSql(sql, { dialect: "pg", action: "read" }).redundantPredicates, 1);
});

test("compactness counts physical references and separators per statement", async () => {
  const { analyzeQuality } = await import("./quality.mjs");
  const sql = `WITH RECURSIVE walk(id) AS (
    SELECT id FROM docs UNION SELECT id FROM walk
  )
  SELECT 'UNION ALL FROM docs' FROM walk JOIN "docs" d ON true
  UNION ALL SELECT id FROM docs JOIN docs e ON true /* UNION FROM docs */`;
  const samples = ["query_0", "query_1"].map((id) => ({
    scenario: "indexed-memberships",
    id,
    sql,
    maxSubqueryDepth: 1,
  }));
  const quality = analyzeQuality(samples, "pg");
  assert.equal(quality.compactnessBytes.pass, true);
  assert.deepEqual(quality.unionBranches, {
    maxUnionBranches: 2,
    meanUnionBranches: 2,
    pass: true,
  });
  assert.equal(quality.repeatedTableRefs.maxRepeatedTableRefs, 4);
  assert.equal(quality.repeatedTableRefs.pass, true);
});

test("compactness rejects bloated unions and identifies the peak table", async () => {
  const { analyzeQuality } = await import("./quality.mjs");
  const sql = Array(12)
    .fill("SELECT '" + "é".repeat(500) + "' FROM docs")
    .join("\nUNION ALL\n");
  const quality = analyzeQuality(
    [{ scenario: "lineage", id: "query_2", sql, maxSubqueryDepth: 1 }],
    "sqlite",
  );
  const bytes = Buffer.byteLength(sql);
  assert.deepEqual(quality.compactnessBytes, {
    p95SqlBytes: bytes,
    maxSqlBytes: bytes,
    pass: false,
  });
  assert.deepEqual(quality.unionBranches, {
    maxUnionBranches: 11,
    meanUnionBranches: 11,
    pass: false,
  });
  assert.deepEqual(quality.repeatedTableRefs, {
    maxRepeatedTableRefs: 12,
    scenario: "lineage",
    op: "query_2",
    table: "docs",
    pass: false,
  });
  assert.equal(quality.pass, false);
});

test("strict comparisons imply non-null only within the same conjunction", async () => {
  const { analyzeSql } = await import("./quality.mjs");
  for (const op of ["=", "!=", "<", "<=", ">", ">=", "IN"]) {
    const rhs = op === "IN" ? "(1,2)" : "1";
    const predicate = "t.x " + op + " " + rhs;
    const count = (where) => analyzeSql("SELECT 1 FROM t WHERE " + where).redundantPredicates;
    assert.equal(count("t.x IS NOT NULL AND (" + predicate + ")"), 1, op);
    assert.equal(count("t.x IS NOT NULL OR " + predicate), 0, op);
    assert.equal(count("t.x IS NOT NULL AND (" + predicate + " OR y = 2)"), 0, op);
  }
  assert.equal(analyzeSql("SELECT 1 WHERE x IS NOT NULL AND y >= x").redundantPredicates, 1);
});

test("EXISTS counts only aliases on its own projection", async () => {
  const { analyzeSql } = await import("./quality.mjs");
  const sql = "SELECT EXISTS (SELECT 1 AS v0 FROM (SELECT x AS id FROM t) AS d) AS allowed";
  assert.equal(analyzeSql(sql).unprunedBooleans, 1);
  assert.equal(analyzeSql(sql.replace(" AS v0", "")).unprunedBooleans, 0);
});

test("only PG escape literals without backslashes count", async () => {
  const { analyzeSql } = await import("./quality.mjs");
  const sql = String.raw`SELECT E'viewer', e'it''s', E'a\\b', 'E''text''', "E'column'" -- E'comment'`;
  assert.equal(analyzeSql(sql, { dialect: "pg" }).unnecessaryEscapeStrings, 2);
  assert.equal(analyzeSql(sql, { dialect: "sqlite" }).unnecessaryEscapeStrings, 0);
});
