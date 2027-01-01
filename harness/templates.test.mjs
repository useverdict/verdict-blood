import { test } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { DatabaseSync } from "node:sqlite";
import pg from "pg";

const compiler = new URL("../bin/verdict-stdio", import.meta.url);
function requests(lines, flag = "--compile-stdio") {
  const input = lines
    .map((line, i) => JSON.stringify({ id: String(i), sessionId: "s", ...line }))
    .join("\n");
  const result = spawnSync(compiler.pathname, [flag], { input: input + "\n", encoding: "utf8" });
  assert.equal(result.status, 0, result.stderr);
  return result.stdout
    .trim()
    .split("\n")
    .map((line) => JSON.parse(line));
}

const table = '@table("tasks", id: "text", owner: "text")';
const key = '@primary_key("id")';
const actor = { kind: "identity", entityType: "User", id: "alice" };
const task = (id) => ({ kind: "identity", entityType: "Task", id });
const candidates = ["a", "b", "c", "d"].map(task);
const outer = { outerTable: "tasks", outerColumn: "t.id" };
const operation = { kind: "sql.isAuthorized", actor, action: "read", resourceType: "Task" };

test("negative stdio rejects invalid key annotations", () => {
  const invalid = [
    ...["", "id", '"other"', '"id","owner"'].map((args) => table + " @primary_key(" + args + ")"),
    table + key + key,
    key,
    "@context " + key,
  ];
  const results = requests(
    invalid.map((prefix) => ({ policyVd: prefix + " declare own(Task, User);" })),
    "--negative-stdio",
  );
  for (const result of results) assert.equal(result.rejected, true);
});

test("outer assertions validate table identity and key metadata", () => {
  const policyVd = table + key + ' declare own(Task, User); allow(u, "read", t) if own(t,u);';
  const checks = [
    ["tasks", true, true],
    ["public.tasks", false, true],
    ["public.tasks", true, false],
    ["app.tasks", false, false],
    ["tasks.", false, false],
    [".tasks", false, false],
    ["a.b.tasks", false, false],
    ["tasks;drop", false, false],
  ];
  const [, description, ...plans] = requests([
    { op: "load", policyVd },
    { op: "describe" },
    ...checks.map(([outerTable, useSearchPath]) => ({
      op: "compile",
      operation,
      sqlContext: { ...outer, outerTable, useSearchPath },
    })),
  ]);
  assert.equal(description.tables[0].primaryKey, "id");
  for (const [i, plan] of plans.entries()) assert.equal(plan.ok, checks[i][2], checks[i][0]);
});

test("outer assertions require the declared key and resource type", () => {
  const declaration = ' declare own(Task, User); allow(u, "read", t) if own(t,u);';
  const compile = { op: "compile", operation, sqlContext: outer };
  const [, missing, , wrongType, wrongMode] = requests([
    { op: "load", policyVd: table + declaration },
    compile,
    { op: "load", policyVd: table + key + declaration },
    { ...compile, operation: { ...operation, resourceType: "Other" } },
    { ...compile, operation: { ...operation, mode: "bad" } },
  ]);
  for (const plan of [missing, wrongType, wrongMode])
    assert.equal(plan.error.code, "COMPILE_ERROR");
});

const rules = `
${table} ${key} @where(active == 1) declare own(Task, User);
@table("tasks", id: "text", parent: "text") @primary_key("id") declare parent(Task, Task);
@table("tasks", id: "text", team: "text") @where(active == 1) ${key} declare team(Task, Team);
@table("members", team: "text", user_id: "text") declare member(Team, User);
ancestor(t,a) if parent(t,a);
ancestor(t,a) if parent(t,p) and ancestor(p,a);
allow(u,"read",t) if own(t,u);
allow(u,"write",t) if own(t,u) and team(t,_);
allow(u,"either",t) if own(t,u) or (team(t,g) and member(g,u));
allow(u,"join",t) if team(t,g) and member(g,u);
allow(u,"inherit",t) if ancestor(t,a) and own(a,u);
deny(User:alice,"either",Task:b);
`;
for (const dialect of ["sqlite", "postgres"]) {
  const postgres = dialect === "postgres";
  test(
    dialect + " outer rows and shared templates execute against the same data",
    { skip: postgres && !process.env.VERDICT_PG_TEST_URL },
    async () => {
      const db = postgres
        ? new pg.Client({ connectionString: process.env.VERDICT_PG_TEST_URL })
        : new DatabaseSync(":memory:");
      if (postgres) await db.connect();
      try {
        const setup = `CREATE TEMP TABLE tasks(id text primary key, owner text, parent text, team text, active integer);
        CREATE TEMP TABLE members(team text,user_id text);
        INSERT INTO tasks VALUES ('a','alice',NULL,NULL,1),('b','bob','a','g',1),('c','alice','b','g',0),('d','alice',NULL,'g',1);
        INSERT INTO members VALUES ('g','alice');`;
        if (postgres) await db.query(setup);
        else db.exec(setup);
        async function execute(plan, kind) {
          assert.equal(plan.ok, true, JSON.stringify(plan));
          if (plan.staticResult) return plan.staticResult.value ?? [];
          const sql =
            kind === "sql.isAuthorized"
              ? "SELECT t.id AS v0 FROM tasks t WHERE " + plan.sql
              : plan.sql;
          const values = plan.params.map((p) => p.value);
          const rows = postgres
            ? (await db.query(sql, values)).rows
            : db.prepare(sql).all(Object.fromEntries(values.map((v, i) => ["?" + (i + 1), v])));
          return kind === "authorize" ? Boolean(rows[0].allowed) : rows.map((row) => row.v0).sort();
        }
        const expected = {
          read: ["a", "d"],
          write: ["d"],
          either: ["a", "d"],
          join: ["b", "d"],
          inherit: ["b", "c"],
        };
        const actions = Object.keys(expected);
        const [loaded, description, ...plans] = requests([
          { op: "load", dialect, policyVd: rules },
          { op: "describe" },
          ...actions.map((action) => ({
            op: "compile",
            operation: { ...operation, action },
            sqlContext: outer,
          })),
        ]);
        assert.ok(loaded.ok, JSON.stringify(loaded));
        assert.equal(
          "primaryKey" in description.tables.find((t) => t.tableName === "members"),
          false,
        );
        for (const [i, plan] of plans.entries()) {
          const action = actions[i];
          assert.deepEqual(await execute(plan, "sql.isAuthorized"), expected[action], plan.sql);
          assert.equal(plan.sql.includes('FROM "tasks"'), action === "inherit", plan.sql);
        }
        const [, ordinary, shared, repeat] = requests([
          { op: "load", dialect, policyVd: rules },
          { op: "compile", operation, sqlContext: { outerColumn: "t.id" } },
          {
            op: "compile",
            operation: { ...operation, mode: "shared" },
            sqlContext: { outerColumn: "t.id" },
          },
          {
            op: "compile",
            operation: { ...operation, mode: "shared", action: "write" },
            sqlContext: { outerColumn: "t.id" },
          },
        ]);
        assert.match(ordinary.sql, /FROM "tasks"/);
        assert.deepEqual(await execute(ordinary, "sql.isAuthorized"), expected.read);
        assert.equal(repeat.cacheHit, true);
        assert.equal(repeat.sql, shared.sql);
        assert.deepEqual(await execute(shared, "sql.isAuthorized"), expected.read);
        assert.deepEqual(await execute(repeat, "sql.isAuthorized"), expected.write);
        for (const kind of [
          "authorize",
          "enumerate",
          "filter",
          "sql.isAuthorized",
          "sql.authorizedIds",
        ]) {
          const input = {
            ...operation,
            kind,
            resource: task("a"),
            candidates,
            candidateDomain: candidates,
          };
          const compile = (action, mode) => ({
            op: "compile",
            operation: { ...input, action, mode },
            ...(kind === "sql.isAuthorized" ? { sqlContext: outer } : {}),
          });
          const names = ["read", "write", "either", "unknown", "inherit"];
          const [, ...all] = requests([
            { op: "load", dialect, policyVd: rules },
            ...names.map((a) => compile(a, "shared")),
            ...names.map((a) => compile(a, "specialized")),
          ]);
          for (const [i, action] of names.entries()) {
            const shared = all[i];
            const specialized = all[i + names.length];
            assert.equal(shared.cacheHit, i !== 0);
            assert.equal(shared.sql, all[0].sql);
            assert.ok(shared.params.some((p) => p.kind === "text" && p.value === action));
            assert.notEqual(specialized.cacheHit, true);
            const result = await execute(shared, kind);
            assert.deepEqual(result, await execute(specialized, kind), kind + " " + action);
            if (action === "unknown") assert.deepEqual(result, kind === "authorize" ? false : []);
          }
        }
      } finally {
        if (postgres) await db.end();
        else db.close();
      }
    },
  );
}

test("describe resolves helper, equality and constant actions by specialized type", () => {
  const policyVd = `
    const $read = "read";
    @context declare grant(User,Task,string);
    permission(Bot:b,"run"); permission(User:u,"view");
    allow(u,a,t) if permission(u,a) and grant(v,t,x);
    allow(u,$read,t) if grant(u,t,a);
    allow(u,a,t) if grant(u,t,a) and (a = "write" or a = "edit");
    allow(u,a,t) if grant(u,t,a);
    allow(Bot:b,"all",_) if grant(u,t,a);
    deny(User:u,"blocked",Task:t);
  `;
  const [loaded, meta, , general] = requests([
    { op: "load", policyVd },
    { op: "describe" },
    { op: "load", profile: "general", policyVd: "p(1); p(true); p(2); p(1,2);" },
    { op: "describe" },
  ]);
  assert.equal(loaded.ok, true, JSON.stringify(loaded));
  assert.deepEqual(meta.authorizations, [
    { actorType: "Bot", resourceType: "Task", actions: ["run"], openAction: false },
    { actorType: "Bot", resourceType: "any", actions: ["all"], openAction: false },
    {
      actorType: "User",
      resourceType: "Task",
      actions: ["edit", "read", "view", "write"],
      openAction: true,
    },
  ]);
  const signatures = [
    ["Bot", "string", "Task"],
    ["Bot", "string", "any"],
    ["User", "string", "Task"],
  ];
  assert.deepEqual(meta.predicateSignatures, [
    { predicate: "allow", arity: 3, signatures },
    { predicate: "authorize", arity: 3, signatures },
    { predicate: "deny", arity: 3, signatures: [["User", "string", "Task"]] },
    { predicate: "grant", arity: 3, signatures: [["User", "Task", "string"]] },
    {
      predicate: "permission",
      arity: 2,
      signatures: [
        ["Bot", "string"],
        ["User", "string"],
      ],
    },
  ]);
  assert.deepEqual(general.authorizations, []);
  assert.deepEqual(general.predicateSignatures, [
    { predicate: "p", arity: 1, signatures: [["boolean"], ["int"]] },
    { predicate: "p", arity: 2, signatures: [["int", "int"]] },
  ]);
});

for (const dialect of ["sqlite", "postgres"]) {
  const pgMode = dialect === "postgres";
  test(
    dialect + " symbolic slots match runtime binds and execute after warming",
    {
      skip: pgMode && !process.env.VERDICT_PG_TEST_URL,
    },
    async () => {
      const policyVd = `
      declare $limit: int;
      @context declare grant(User,Task,int);
      allow(u,"read",t) if grant(u,t,n) and n < $limit;
      allow(u,"all",_) if grant(u,t,n);
      @table("tasks", id: "text", owner: "text") @primary_key("id") declare own(Task,User);
      allow(u,"own",t) if own(t,u);
    `;
      const userShape = { kind: "identity", entityType: "User" };
      const taskShape = { kind: "identity", entityType: "Task" };
      const number = { kind: "int", value: "2" };
      const runtime = {
        runtimeBindings: { limit: { kind: "int", value: "3" } },
        contextFacts: [{ predicate: "grant", terms: [actor, task("a"), number] }],
      };
      const context = [0, 1, 2].map((column) => ({
        source: "context",
        predicate: "grant",
        arity: 3,
        column,
      }));
      const limit = { source: "global", name: "limit" };
      const arg = (index) => ({ source: "arg", index });
      const auth = { kind: "authorize", actor, resource: task("a"), action: "read" };
      const shape = { ...auth, actor: userShape, resource: taskShape };
      const cases = [
        [shape, auth, [...context, "actor", "resource", limit]],
        [
          { ...shape, mode: "shared", action: "" },
          { ...auth, mode: "shared" },
          [...context, "action", "actor", "resource", limit],
        ],
        [
          { ...operation, kind: "enumerate", actor: userShape },
          { ...operation, kind: "enumerate" },
          [...context, "actor", limit],
        ],
        [
          { kind: "filter", actor: userShape, action: "all", candidates: [taskShape] },
          { kind: "filter", actor, action: "all", candidates },
          ["candidates", ...context, "actor"],
        ],
        [
          {
            ...operation,
            kind: "sql.authorizedIds",
            actor: userShape,
            candidateDomain: [taskShape],
          },
          { ...operation, kind: "sql.authorizedIds", candidateDomain: candidates },
          ["candidates", ...context, "actor", limit],
        ],
        [
          {
            kind: "query",
            predicate: "grant",
            args: [{ free: "x" }, { bound: taskShape }, { bound: { kind: "int" } }],
          },
          {
            kind: "query",
            predicate: "grant",
            args: [{ free: "x" }, { bound: task("a") }, { bound: number }],
          },
          [...context, arg(1), arg(2)],
        ],
        [
          { kind: "prove", predicate: "grant", terms: [userShape, taskShape, { kind: "int" }] },
          { kind: "prove", predicate: "grant", terms: [actor, task("a"), number] },
          [...context, arg(0), arg(1), arg(2)],
        ],
        [
          { ...operation, actor: userShape, action: "own" },
          { ...operation, action: "own" },
          ["actor"],
          outer,
        ],
        [
          {
            kind: "sql.isAuthorized",
            mode: "shared",
            pairs: [[userShape, taskShape]],
            fragments: [{}, {}],
          },
          {
            kind: "sql.isAuthorized",
            mode: "shared",
            pairs: [[actor, task("a")]],
            fragments: [{ action: "read" }, { action: "own" }],
          },
          [...context, "action", limit, ...context, "action", limit],
        ],
      ];
      const [loaded, ...plans] = requests([
        { op: "load", dialect, policyVd },
        ...cases.flatMap(([symbolic, concrete, , sqlContext]) => [
          { op: "compile", templateOnly: true, operation: symbolic, sqlContext },
          { op: "compile", ...runtime, operation: concrete, sqlContext },
        ]),
      ]);
      assert.equal(loaded.ok, true, JSON.stringify(loaded));
      const db = pgMode
        ? new pg.Client({ connectionString: process.env.VERDICT_PG_TEST_URL })
        : new DatabaseSync(":memory:");
      if (pgMode) await db.connect();
      try {
        const setup = "CREATE TEMP TABLE tasks(id text primary key, owner text)";
        if (pgMode) await db.query(setup);
        else db.exec(setup);
        for (const [i, [, concrete, origins]] of cases.entries()) {
          const [template, plan] = plans.slice(i * 2, i * 2 + 2);
          assert.equal(template.ok, true, JSON.stringify(template));
          assert.equal(plan.cacheHit, true, JSON.stringify(plan));
          assert.equal(template.sql, plan.sql);
          assert.deepEqual(
            template.params,
            plan.params.map(({ kind, origin }) => ({ kind, origin })),
          );
          assert.deepEqual(
            template.params.map((p) => p.origin),
            origins.map((source) => (typeof source === "string" ? { source } : source)),
            concrete.kind,
          );
          for (const { kind, origin } of template.params) {
            if (origin.source === "context" || origin.source === "candidates") {
              assert.equal(kind, pgMode ? (origin.column === 2 ? "int8[]" : "text[]") : "json");
            }
          }
          if (concrete.kind === "authorize") {
            const values = plan.params.map((p) => p.value);
            const row = pgMode
              ? (await db.query(plan.sql, values)).rows[0]
              : db
                  .prepare(plan.sql)
                  .get(Object.fromEntries(values.map((v, j) => ["?" + (j + 1), v])));
            assert.equal(Boolean(row.allowed), true);
          }
          if (concrete.action === "own") assert.doesNotMatch(plan.sql, /FROM "tasks"/);
        }
      } finally {
        if (pgMode) await db.end();
        else db.close();
      }
    },
  );
}

test("bound queries return one row per successful goal", () => {
  const policyVd = `
    @table("grants", actor: "text", folder: "text") declare grant(string, string);
    @table("parents", child: "text", parent: "text") declare parent(string, string);
    direct(u, "read", f) if grant(u, f);
    fact("alice", "read", "root");
    access(u, "read", f) if grant(u, f);
    access(u, "read", f) if parent(f, p) and access(u, "read", p);
  `;
  const db = new DatabaseSync(":memory:");
  db.exec(`
    CREATE TABLE grants(actor TEXT, folder TEXT);
    INSERT INTO grants VALUES ('alice','root'), ('alice','root'), ('bob','other');
    CREATE TABLE parents(child TEXT, parent TEXT);
    INSERT INTO parents VALUES ('leaf','mid'), ('mid','root'), ('mid','leaf'), ('other','other');
  `);
  const cases = [
    ["read", "root", [1]],
    ["read", "leaf", [1]],
    ["read", "other", []],
    ["write", "root", []],
    ["read", "root", [1], "direct"],
    ["read", "root", [1], "fact"],
  ];
  const [, ...plans] = requests([
    { op: "load", dialect: "sqlite", policyVd },
    ...cases.map(([action, folder, , predicate = "access"]) => ({
      op: "compile",
      operation: {
        kind: "query",
        predicate,
        args: ["alice", action, folder].map((value) => ({ bound: { kind: "string", value } })),
      },
    })),
  ]);
  for (const [i, plan] of plans.entries()) {
    assert.equal(plan.ok, true, JSON.stringify(plan));
    const rows = db.prepare(plan.sql).all(...plan.params.map((p) => p.value));
    assert.deepEqual(
      rows.map((row) => row.v0),
      cases[i][2],
      plan.sql,
    );
  }
  db.close();
});

test("SQLite hoists only shared lookups across a mapped union", () => {
  const db = new DatabaseSync(":memory:");
  db.exec(`
    CREATE TABLE a(c0 TEXT, c1 TEXT);
    CREATE TABLE b(c0 TEXT, c1 TEXT);
    CREATE INDEX a_lookup ON a(c0);
    CREATE INDEX b_lookup ON b(c0);
    CREATE TABLE reach(c0 TEXT, c1 TEXT);
    INSERT INTO a VALUES ('alice','one');
    INSERT INTO b VALUES ('bob','two');
    INSERT INTO reach VALUES ('alice','bob');
  `);
  const policyVd = `
    @table("a", c0: "text", c1: "text") declare direct(User, Task);
    @table("b", c0: "text", c1: "text") declare direct(User, Task);
    @table("reach", c0: "text", c1: "text") declare reach(User, User);
    allow(u,"read",d) if (direct(u,d) and "read" = "read") or (reach(u,v) and direct(v,d));
    allow(u,"list",d) if (direct(u,d) and "read" = "read") or direct(u,d);
  `;
  const [, ...plans] = requests([
    { op: "load", dialect: "sqlite", policyVd },
    ...["read", "list"].map((action) => ({
      op: "compile",
      operation: { ...operation, kind: "enumerate", action },
    })),
  ]);
  for (const plan of plans) {
    assert.equal(plan.ok, true, JSON.stringify(plan));
  }
  const shared = plans[1];
  const values = shared.params.map((p) => p.value);
  const details = db.prepare("EXPLAIN QUERY PLAN " + shared.sql).all(...values);
  for (const index of ["a_lookup", "b_lookup"]) {
    assert.ok(
      details.some(({ detail }) => detail.includes(index + " (c0=?)")),
      shared.sql,
    );
  }
  const result = (plan) =>
    db
      .prepare(plan.sql)
      .all(...plan.params.map((p) => p.value))
      .map((row) => row.v0)
      .sort();
  assert.deepEqual(result(plans[0]), ["one", "two"]);
  assert.deepEqual(result(plans[1]), ["one"]);
  assert.match(plans[0].sql, /\bOR\s+EXISTS/);
  assert.doesNotMatch(plans[1].sql, /\bOR\b/);
  db.close();
});

test("describe groups invariant branches and distinguishes context overloads", () => {
  const policyVd = `
    @context declare p(int);
    @context declare p(string);
    @table("pairs", a: "integer", b: "integer") declare p(int,int);
    declare q(int);
    assume not q(1);
    @data_invariant("unique") unique_pair: assume x = y if p(x,y) or q(x) and q(y);
    @data_invariant assume not p(x);
  `;
  const [loaded, meta] = requests([{ op: "load", policyVd }, { op: "describe" }]);
  assert.equal(loaded.ok, true, JSON.stringify(loaded));
  assert.deepEqual(meta.dataInvariants, [
    {
      id: "unique_pair",
      label: "unique_pair",
      rule: "assume x = y if p(x, y) or q(x) and q(y)",
      rationale: "unique",
      predicates: ["p", "q"],
      contextPredicates: [],
    },
    { id: "#assume_3", rule: "assume not p(x)", predicates: ["p"], contextPredicates: ["p"] },
  ]);
});
