#!/usr/bin/env node
import { spawn } from "node:child_process";
import { createInterface } from "node:readline";
import { DatabaseSync } from "node:sqlite";
import pg from "pg";
import { appendFileSync } from "node:fs";

const args = process.argv.slice(2);
const opt = (name, fallback) => {
  const i = args.indexOf(name);
  return i < 0 ? fallback : args[i + 1];
};
const negative = args.includes("--negative-stdio");
const dialect = opt("--dialect", "pg");
const compiler = opt("--compiler");
const invariants = args.includes("--invariants");
const benchmark = args.includes("--benchmark-proofs");
const snapshots = args.includes("--snapshots");
const qualityLog = opt("--quality-log");
if (!compiler || (!negative && (!args.includes("--stdio") || !["pg", "sqlite"].includes(dialect))))
  throw Error(
    "expected --stdio --dialect pg|sqlite --compiler PATH, or --negative-stdio --compiler PATH",
  );
const child = spawn(compiler, [negative ? "--negative-stdio" : "--compile-stdio"], {
  stdio: ["pipe", "pipe", "inherit"],
});
const lines = createInterface({ input: child.stdout })[Symbol.asyncIterator]();
let serial = 0;
async function frontend(request) {
  const { id, ok, compileMicros: _compileMicros, error, ...describe } = await call(request, true);
  if (ok) return { id, ok: true, accepted: true, describe };
  if (error.code === "COMPILE_ERROR")
    return { id, ok: true, accepted: false, errorMessage: error.message };
  return { id, ok, error };
}

async function call(request, allowError = false) {
  child.stdin.write(JSON.stringify(request) + "\n");
  const line = await lines.next();
  if (line.done) throw Error("compiler exited unexpectedly");
  const result = JSON.parse(line.value);
  if (result.id !== request.id) throw Error("compiler response ID mismatch");
  if (!result.ok && !allowError) throw Error(`${result.error?.code}: ${result.error?.message}`);
  return result;
}
const quote = (s) => '"' + String(s).replaceAll('"', '""') + '"';
const tableName = (s) => String(s).split(".").map(quote).join(".");
const raw = (v) =>
  v == null ? null : v.kind === "identity" ? v.id : v.kind === "timestamptz" ? v.iso : v.value;
function bind({ kind, value }) {
  if (dialect !== "sqlite") return value;
  if (kind === "bool") return value ? 1 : 0;
  if (kind === "json") return value;
  if (kind === "int8" || kind === "int4") return BigInt(value);
  return value;
}
const physical = (type, d) => {
  if (d === "sqlite")
    return /^(integer|bigint|boolean)$/.test(type) ? "INTEGER" : "TEXT COLLATE BINARY";
  if (type === "text" || type === "varchar") return `${type} COLLATE "C"`;
  return { "timestamptz:s": "timestamptz", "timestamptz:ms": "timestamptz" }[type] ?? type;
};
const typeFor = (t) =>
  t === "int"
    ? "bigint"
    : t === "bool" || t === "boolean"
      ? "boolean"
      : t === "timestamptz"
        ? "timestamptz"
        : "text";
const canonicalTables = (b) =>
  b.declarations.predicates
    .filter((p) => p.kind === "fact")
    .map((p) => ({
      tableName: p.name,
      columns: p.argTypes.map((t, i) => ({ name: `c${i}`, sqlType: typeFor(t), nullable: false })),
      rows: (b.groundFacts ?? [])
        .filter((f) => f.predicate === p.name)
        .map((f) => Object.fromEntries(f.terms.map((v, i) => [`c${i}`, v]))),
    }));
function timestamp(micros) {
  const us = BigInt(micros);
  const seconds = (us - (((us % 1000000n) + 1000000n) % 1000000n)) / 1000000n;
  const base = new Date(Number(seconds) * 1000).toISOString().slice(0, 19);
  const fraction = String(us - seconds * 1000000n).padStart(6, "0");
  return {
    kind: "timestamptz",
    epochMicros: String(us),
    iso: base + (fraction !== "000000" ? "." + fraction : "") + "Z",
  };
}
function cell(v, type) {
  if (v == null) return null;
  if (type === "timestamptz:s" || type === "timestamptz:ms") {
    return timestamp(BigInt(v.value) * (type.endsWith(":s") ? 1000000n : 1000n)).iso;
  }
  if (v.kind === "timestamptz" && v.epochMicros != null) return timestamp(v.epochMicros).iso;
  return raw(v);
}
async function database(bundle) {
  let db, client, schema;
  if (dialect === "sqlite") db = new DatabaseSync(":memory:");
  else {
    client = new pg.Client({
      types: { getTypeParser: (oid) => (oid === 1184 ? String : pg.types.getTypeParser(oid)) },
      connectionString: opt("--postgres-url", process.env.VERDICT_PG_TEST_URL),
    });
    await client.connect();
  }
  const exec = async (sql, params = []) => {
    if (client) return (await client.query(sql, params)).rows;
    const stmt = db.prepare(sql);
    stmt.setReadBigInts(true);
    return stmt.all(...params);
  };
  const close = async () => {
    if (!client) return db.close();
    try {
      if (schema) await client.query(`DROP SCHEMA ${quote(schema)} CASCADE`);
    } finally {
      await client.end();
    }
  };
  try {
    if (client) {
      const name = `fuzz_blood_${process.pid}_${Math.random().toString(36).slice(2, 10)}`;
      await client.query(`CREATE SCHEMA ${quote(name)}`);
      schema = name;
      await client.query(`SET search_path TO ${quote(name)}`);
    }
    const tables = bundle.physicalTables?.length ? bundle.physicalTables : canonicalTables(bundle);
    if (
      client &&
      (benchmark || invariants) &&
      Math.floor(Number((await exec("SHOW server_version_num"))[0].server_version_num) / 10000) !==
        18
    )
      throw Error("Expected PostgreSQL 18");
    if (client) await exec("SET TIME ZONE 'UTC'");
    for (const t of tables) {
      await exec(
        `CREATE TABLE ${tableName(t.tableName)} (${t.columns.map((c) => `${quote(c.name)} ${physical(c.sqlType, dialect)}${c.nullable ? "" : " NOT NULL"}`).join(", ")})`,
      );
      for (const idx of t.indexes ?? [])
        await exec(
          `CREATE INDEX ${quote(idx.name)} ON ${tableName(t.tableName)} (${idx.columns.map(quote).join(", ")})`,
        );
      for (const row of t.rows ?? []) {
        const vals = t.columns.map((c) => {
          const value = cell(row[c.name], c.sqlType);
          if (dialect === "sqlite" && row[c.name]?.kind === "int") return BigInt(value);
          return dialect === "sqlite" && typeof value === "boolean" ? Number(value) : value;
        });
        await exec(
          `INSERT INTO ${tableName(t.tableName)} VALUES (${vals.map((_, i) => (dialect === "pg" ? `$${i + 1}` : "?")).join(", ")})`,
          vals,
        );
      }
    }
    return { exec, tables, close };
  } catch (e) {
    await close();
    throw e;
  }
}
const key = (x) => JSON.stringify(x);
function compareValue(a, b) {
  const kinds = ["bool", "int", "timestamptz", "string", "identity"];
  if (a.kind !== b.kind) return kinds.indexOf(a.kind) - kinds.indexOf(b.kind);
  if (a.kind === "int" || a.kind === "timestamptz") {
    const x = BigInt(a.epochMicros ?? a.value),
      y = BigInt(b.epochMicros ?? b.value);
    return x < y ? -1 : x > y ? 1 : 0;
  }
  if (a.kind === "bool") return Number(a.value) - Number(b.value);
  return (
    Buffer.compare(Buffer.from(a.entityType ?? ""), Buffer.from(b.entityType ?? "")) ||
    Buffer.compare(Buffer.from(raw(a)), Buffer.from(raw(b)))
  );
}
function sortedUnique(values) {
  return [...new Map(values.map((v) => [key(v), v])).values()].sort((a, b) => {
    if (!Array.isArray(a)) return compareValue(a, b);
    for (let i = 0; i < a.length; i++) {
      const order = compareValue(a[i], b[i]);
      if (order) return order;
    }
    return 0;
  });
}
function ground(value, type, tag) {
  if (tag != null) type = String(tag);
  if (value == null) throw Error("unexpected null result");
  if (type === "int" || type === "integer" || type === "bigint")
    return { kind: "int", value: String(value) };
  if (type === "bool" || type === "boolean")
    return {
      kind: "bool",
      value: value === true || value === 1 || value === 1n || value === "true",
    };
  if (type === "string" || type === "text") return { kind: "string", value: String(value) };
  if (type === "timestamptz") {
    const fraction = String(value).match(/\.(\d+)/)?.[1] ?? "";
    const whole = String(value).replace(/\.\d+/, "");
    return timestamp(BigInt(new Date(whole).getTime()) * 1000n + BigInt(fraction.padEnd(6, "0")));
  }
  if (!type) throw Error("missing result type");
  return { kind: "identity", entityType: type, id: String(value) };
}
function decode(row, i, types, column) {
  const keys = Object.keys(row);
  const val = row[`t${i}_value`] ?? row[column ?? `v${i}`] ?? row[keys[i]];
  return ground(val, types?.[i], row[`t${i}_tag`]);
}
const valueType = (v) =>
  v?.kind === "identity" ? v.entityType : v?.kind === "bool" ? "boolean" : v?.kind;
const literal = (v) => {
  const x = raw(v);
  if (v.kind === "bool") return dialect === "pg" ? (x ? "TRUE" : "FALSE") : x ? "1" : "0";
  if (v.kind === "int") {
    if (!/^-?\d+$/.test(String(x))) throw Error("invalid integer candidate");
    return String(x);
  }
  return "'" + String(x).replaceAll("'", "''") + "'";
};
function hostDomain(candidates, cols) {
  const rows = candidates.map((pair) => `(${pair.map(literal).join(", ")})`);
  if (dialect === "pg") {
    return `SELECT ${cols.map(quote).join(", ")} FROM (VALUES ${rows.join(", ")}) AS domain(${cols.map(quote).join(", ")})`;
  }
  const fields = cols.map((col, i) => `column${i + 1} AS ${quote(col)}`);
  return `SELECT ${fields.join(", ")} FROM (VALUES ${rows.join(", ")})`;
}
async function explainPlan(db, sql, params) {
  if (dialect === "sqlite") return db.exec("EXPLAIN QUERY PLAN " + sql, params);
  // Small fixtures often fit on one page. Test indexability only during replay.
  await db.exec("BEGIN");
  try {
    await db.exec("SET LOCAL enable_seqscan = off");
    return await db.exec("EXPLAIN (FORMAT JSON, COSTS OFF) " + sql, params);
  } finally {
    await db.exec("ROLLBACK");
  }
}
async function execute(db, plan, operation, repeats) {
  if (plan.staticResult)
    return {
      result: plan.staticResult,
      telemetry: { compileMicros: plan.compileMicros, sql: [], paramCount: 0 },
    };
  if (plan.unsupported) return { result: { kind: "unsupported", reason: plan.reason } };
  let sql = plan.sql;
  const params = (plan.params ?? []).map(bind);
  if (plan.resultKind === "predicate") {
    const pairs = operation.pairs;
    const candidates =
      pairs ??
      (operation.candidateDomain ?? [])
        .filter((v) => !plan.resultTypes?.length || valueType(v) === plan.resultTypes[0])
        .map((x) => [x]);
    if (!candidates.length)
      return {
        result: { kind: "values", values: [] },
        telemetry: { compileMicros: plan.compileMicros, sql: [], paramCount: 0 },
      };
    const cols = pairs ? [operation.actorColumn, operation.resourceColumn] : ["id"];
    const domain = hostDomain(candidates, cols);
    const fields = cols.map((c) => `c.${quote(c)}`).join(", ");
    sql = pairs
      ? `SELECT ${fields}, ${sql} FROM (${domain}) AS c`
      : `SELECT ${fields} FROM (${domain}) AS c WHERE ${sql}`;
  }
  const timings = [];
  const plans = [];
  let rows, explain;
  for (let i = 0; i < repeats; i++) {
    const start = performance.now();
    rows = await db.exec(sql, params);
    timings.push(performance.now() - start);
    explain =
      benchmark && dialect === "pg"
        ? await db.exec("EXPLAIN (ANALYZE, FORMAT JSON) " + sql, params)
        : await explainPlan(db, sql, params);
    if (benchmark && dialect === "pg") plans.push(explain[0]["QUERY PLAN"][0]);
  }
  const middle = Math.floor(repeats / 2);
  const executionMs = timings.sort((a, b) => a - b)[middle];
  if (plans.length) {
    plans.sort((a, b) => a["Execution Time"] - b["Execution Time"]);
    explain = [{ "QUERY PLAN": [plans[middle]] }];
  }
  let result;
  if (plan.resultKind === "proofEdges") {
    ({ result } = await call({ id: "decodeProof", op: "decodeProof", rows }));
  } else if (plan.resultKind === "boolean") {
    const v = rows[0] && Object.values(rows[0])[0];
    result = { kind: "boolean", value: !!v && v !== "f" && v !== "false" };
  } else if (plan.resultKind === "tuples") {
    const n = plan.resultTypes?.length ?? operation.args?.filter((a) => "free" in a).length ?? 0;
    result = {
      kind: "tuples",
      tuples: sortedUnique(
        rows.map((r) => Array.from({ length: n }, (_, i) => decode(r, i, plan.resultTypes))),
      ),
    };
  } else if (plan.resultKind === "predicate") {
    const pairs = operation.pairs;
    const types = plan.resultTypes;
    const vals = rows.map((r) =>
      pairs
        ? [
            ground(r[operation.actorColumn], valueType(pairs[0][0])),
            ground(r[operation.resourceColumn], valueType(pairs[0][1])),
            ...Object.values(r)
              .slice(2)
              .map((v) => ground(v, "boolean")),
          ]
        : ground(r.id, types[0]),
    );
    result = pairs
      ? { kind: "tuples", tuples: sortedUnique(vals) }
      : { kind: "values", values: sortedUnique(vals) };
  } else {
    let values;
    if (operation.kind === "filter" && rows.length && "candidate_index" in rows[0]) {
      const selected = new Set(rows.map((r) => Number(r.candidate_index)));
      values = operation.candidates.filter((_, i) => selected.has(i));
    } else {
      values = sortedUnique(rows.map((r) => decode(r, 0, plan.resultTypes, plan.resultColumn)));
      if (operation.kind === "filter") {
        const allowed = new Set(values.map(key));
        values = operation.candidates.filter((v) => allowed.has(key(v)));
      }
    }
    result = { kind: "values", values };
  }
  return {
    result,
    telemetry: {
      ...(invariants && { rowCount: rows.length }),
      ...(benchmark
        ? {
            executionMs,
            wireRows: rows.length,
            wireBytes: rows.reduce(
              (sum, row) =>
                sum +
                Object.values(row).reduce(
                  (n, v) =>
                    n +
                    (v == null
                      ? 0
                      : Buffer.byteLength(typeof v === "object" ? JSON.stringify(v) : String(v))),
                  0,
                ),
              0,
            ),
          }
        : {}),
      compileMicros: plan.compileMicros,
      sql: [sql],
      paramCount: params.length,
      explain:
        dialect === "pg" ? explain[0]["QUERY PLAN"] : explain.map((r) => ({ detail: r.detail })),
    },
  };
}
async function evaluate(bundle) {
  const db = snapshots
    ? { tables: bundle.physicalTables, close: () => {} }
    : await database(bundle);
  const sessionId = `s${serial++}`;
  let loaded = false;
  try {
    await call({
      id: `${sessionId}:load`,
      op: "load",
      sessionId,
      dialect: dialect === "pg" ? "postgres" : "sqlite",
      profile: bundle.renderedPolicyVd?.includes('@profile("general")')
        ? "general"
        : "authorization",
      policyVd: bundle.renderedPolicyVd,
      tables: db.tables,
      contextPredicates: bundle.declarations.predicates
        .filter((p) => p.acceptContext)
        .map((p) => p.name),
    });
    loaded = true;
    const requests = [];
    for (const request of bundle.requests) {
      const operations = [];
      for (const operation of request.operations) {
        const sqlContext = {
          startParameter: 1,
          outerColumn: operation.pairs ? `c.${quote(operation.resourceColumn)}` : "c.id",
          outerPhysicalType: "text",
          outerActorColumn: operation.pairs ? `c.${quote(operation.actorColumn)}` : "c.actor_id",
          outerActorPhysicalType: "text",
        };
        const plan = await call({
          id: `${sessionId}:${serial++}`,
          op: "compile",
          sessionId,
          requestId: request.id,
          runtimeBindings: request.runtimeBindings,
          contextFacts: request.contextFacts,
          operation: {
            ...operation,
            // Conformance mode describes SQL correlation, which the compiler
            // receives through correlated. Its mode selects template sharing.
            mode: ["correlated", "semi-join"].includes(operation.mode) ? undefined : operation.mode,
            kind:
              { "sql.exists": "sql.isAuthorized", "sql.enumerate": "sql.authorizedIds" }[
                operation.kind
              ] ?? operation.kind,
          },
          ...(operation.kind.startsWith("sql.") ? { sqlContext } : {}),
        });
        if (snapshots) {
          if (!plan.sql && !plan.staticResult) throw Error("Missing plan for " + operation.id);
          operations.push({
            id: operation.id,
            sql: plan.sql ?? "-- <static>",
            params: plan.params?.length ?? 0,
          });
          continue;
        }
        const repeats = benchmark && bundle.seed === "prove-fanout" ? 7 : 1;
        const output = await execute(db, plan, operation, repeats);
        if (qualityLog && output.telemetry?.sql.length) {
          const { id, kind, action, args } = operation;
          const mode = operation.mode ?? (operation.correlated === false ? "semi-join" : undefined);
          const sample = {
            scenario: bundle.seed,
            request: request.id,
            id,
            kind,
            action,
            mode,
            ground: kind === "query" && args.every((arg) => "bound" in arg),
            sql: plan.sql,
          };
          appendFileSync(qualityLog, JSON.stringify(sample) + "\n");
        }
        if (invariants) {
          output.telemetry.compiledSql = plan.sql ?? null;
          output.telemetry.optimizations = plan.optimizations ?? [];
          output.telemetry.cacheHit = plan.cacheHit;
        }
        operations.push({ id: operation.id, ...output });
      }
      requests.push({ id: request.id, operations });
    }
    return requests;
  } finally {
    try {
      if (loaded) await call({ id: `${sessionId}:unload`, op: "unload", sessionId });
    } finally {
      await db.close();
    }
  }
}
try {
  for await (const line of createInterface({ input: process.stdin, crlfDelay: Infinity })) {
    if (!line.trim()) continue;
    let request;
    try {
      request = JSON.parse(line);
      const response =
        request.op === "frontend"
          ? await frontend(request)
          : negative
            ? await call(request)
            : { id: request.id, ok: true, requests: await evaluate(request.bundle) };
      process.stdout.write(JSON.stringify(response) + "\n");
    } catch (e) {
      process.stdout.write(
        JSON.stringify({
          id: request?.id ?? null,
          ok: false,
          error: { code: "EVALUATION_ERROR", message: String(e.message ?? e) },
        }) + "\n",
      );
    }
  }
} finally {
  child.stdin.end();
}
