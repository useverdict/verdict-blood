# Verdict SQL Compiler Specification

This specification defines the **observable behavioral contract** and **automated hill-climbing fitness function** for a clean-room Verdict logic-to-SQL compiler implemented in Blood (`verdict_blood`).

Internal compiler architecture—AST layout, intermediate representations, pass ordering, optimization algorithms, and cache data structures—is deliberately unconstrained. Any Blood-idiomatic design that satisfies the compile boundary, lowering invariants, and conformance gates below is valid.

## 1. Scope and System Boundary

Verdict compiles declarative `.vd` policies (defined in [`LANGUAGE.md`](LANGUAGE.md)) and query/authorization requests directly into single-statement parameterized SQL targeting **PostgreSQL** (primary milestone) and **SQLite** (follow-on milestone).

```text
  @useverdict/conformance (Lean 4 / @useverdict/oracle + CST & EXPLAIN Gates)
          │  NDJSON SemanticBundle (stdio)
          ▼
  harness/worker.mjs (Node host: provisions PG 18 / SQLite tables, executes SQL, collects EXPLAIN)
          │  NDJSON Compiler Protocol (stdio)
          ▼
  bin/verdict-blood (Pure Blood binary: .vd parser, validator, SQL compiler, template cache)
```

- **In scope (Blood binary):** `.vd` lexing, parsing, static validation, negative malformed-input rejection, authorization profile composition (`authorize = allow and not deny`), deductive and physical SQL compilation, session-scoped template caching, and typed parameter binding extraction.
- **Out of scope (Blood binary):** Database drivers or connection pools (owned by `harness/worker.mjs`), AOT client code generation, host-SQL `.sql` template rewriting (`sqlgen`), and proprietary server/serverless runtimes.

## 2. Compile Boundary (Blood NDJSON Stdio Protocol)

The compiled binary `bin/verdict-blood` supports two mutually exclusive CLI flags:

- `verdict-blood --compile-stdio` — persistent session-based compiler over line-delimited JSON on stdin/stdout.
- `verdict-blood --negative-stdio` — malformed-`.vd` validator over line-delimited JSON on stdin/stdout.

Stdout must contain **only** one JSON object per response line; diagnostics or debug logs go to stderr.

### 2.1 `--compile-stdio` commands

Every request has a string `id` and string `op` (`"load"`, `"compile"`, or `"unload"`). Every response echoes `id` and sets `ok: true` or `ok: false`.

#### `load` — parse, validate, and cache one policy session

Request:
```json
{
  "id": "req_1",
  "op": "load",
  "sessionId": "s1",
  "dialect": "postgres",
  "profile": "authorization",
  "policyVd": "@database(\"postgres\")\n...",
  "tables": [
    {
      "tableName": "members",
      "columns": [
        { "name": "user_id", "sqlType": "uuid", "nullable": false }
      ],
      "indexes": [
        { "name": "idx_members_user", "method": "btree", "columns": ["user_id"] }
      ]
    }
  ]
}
```
- `dialect`: `"postgres"` or `"sqlite"`.
- `profile`: `"authorization"` or `"general"`.
- `tables` (optional): physical schema metadata matching `SemanticBundle.physicalTables` (useful for Level 1 canonical 1:1 table projections or schema checks). Note that unqualified `@table("foo", ...)` references resolve against the active database search path (`search_path` in PostgreSQL, `main` in SQLite), so the compiler must **not** force a `"public".` prefix onto unqualified table names.

Response (success):
```json
{ "id": "req_1", "ok": true, "compileMicros": 420 }
```

Response (error):
```json
{ "id": "req_1", "ok": false, "error": { "code": "COMPILE_ERROR", "message": "..." } }
```

#### `compile` — compile one operation against a loaded session

Request:
```json
{
  "id": "req_2",
  "op": "compile",
  "sessionId": "s1",
  "requestId": "r0",
  "runtimeBindings": { "now": { "kind": "int", "value": "1735000000" } },
  "contextFacts": [
    {
      "predicate": "token_group",
      "terms": [
        { "kind": "identity", "entityType": "User", "id": "alice" },
        { "kind": "identity", "entityType": "Group", "id": "editors" }
      ]
    }
  ],
  "operation": {
    "id": "op_1",
    "kind": "authorize",
    "actor": { "kind": "identity", "entityType": "User", "id": "alice" },
    "action": "read",
    "resource": { "kind": "identity", "entityType": "Document", "id": "doc1" }
  },
  "sqlContext": {
    "startParameter": 1,
    "outerColumn": "c.id",
    "outerPhysicalType": "uuid",
    "outerActorColumn": "c.actor_id",
    "outerActorPhysicalType": "uuid"
  }
}
```

Supported `operation.kind` values match `@useverdict/oracle` `BundleOperation`:
- `"authorize"` (`actor`, `action`, `resource`) -> boolean decision.
- `"enumerate"` (`actor`, `action`, `resourceType`) -> set of matching `GroundValue` resources.
- `"filter"` (`actor`, `action`, `candidates[]`) -> subset of `candidates` preserving input order and multiplicity.
- `"query"` (`predicate`, optional `relation`, `args[]` of `{ bound }` or `{ free, typeName? }`) -> set of ground tuples for the free variables in left-to-right order.
- `"sql.exists"` (`actor`, `action`, `correlated`, optional `mode`, `traversal`, `actorColumn`, `resourceColumn`, `pairs`, `fragments`, `candidateDomain`) -> composable SQL boolean predicate referencing `sqlContext.outerColumn` (and `outerActorColumn` for 2-column correlation), starting parameter numbering at `sqlContext.startParameter`.
- `"sql.enumerate"` (`actor`, `action`, `resourceType`, `candidateDomain`) -> composable SQL query returning one column (named by `resultColumn`) of authorized resource values.
- `"prove"` (`predicate`, optional `relation`, `terms[]`) -> boolean plus grounded proof witness steps (Milestone M3; may return `{ "unsupported": true, "reason": "prove-unsupported" }` in earlier milestones).

Response (success — SQL plan):
```json
{
  "id": "req_2",
  "ok": true,
  "sql": "SELECT EXISTS (...) AS allowed",
  "params": [
    { "kind": "uuid", "value": "00000000-0000-0000-0000-000000000001" }
  ],
  "resultKind": "boolean",
  "resultColumn": "allowed",
  "resultTypes": ["Document"],
  "cacheHit": true,
  "compileMicros": 35
}
```

Response (success — static zero-query decision, e.g., provably empty or non-UUID input against a strictly `uuid` column):
```json
{
  "id": "req_2",
  "ok": true,
  "staticResult": { "kind": "boolean", "value": false },
  "compileMicros": 12
}
```

Response (success — explicitly unsupported operation for current milestone):
```json
{
  "id": "req_2",
  "ok": true,
  "unsupported": true,
  "reason": "prove-unsupported"
}
```

**Typed parameter wire format (`params[]`):**

| `kind` | `value` JSON type | Host binding behavior |
| --- | --- | --- |
| `"text"` | `string` | Plain text parameter |
| `"uuid"` | `string` | Validated UUID string |
| `"int4"` / `"int8"` | `string` (decimal) | Exact signed 32/64-bit integer (passed as string to avoid JS float precision loss) |
| `"bool"` | `boolean` | Boolean (`true`/`false` in PG; `1`/`0` in SQLite) |
| `"timestamptz"` | `string` (RFC 3339 UTC) | Timestamp with time zone |
| `"text[]"` / `"uuid[]"` / `"int8[]"` / `"bool[]"` | JSON array of scalars | Native PG array bind (`unnest($N::type[])`) or JSON string in SQLite (`json_each(?N)`) |
| `"json"` | `string` (JSON text) | JSON payload (e.g., SQLite `json_each`) |

**Result decoding contract (`resultKind`):**
- `"boolean"` (`authorize`): query returns 1 row with boolean truthiness (or 0 rows = `false`, >= 1 row = `true`).
- `"values"` (`enumerate`, `filter`, `sql.enumerate`): query returns rows with the projected value column (`resultColumn`, default `"v0"` or first column), decoded according to `resultTypes[0]` (or `(t0_tag, t0_value)` if mixed/tagged). For `filter`, the host preserves candidate order and multiplicity matching the returned allowed set (or returned candidate indices).
- `"tuples"` (`query`): query returns one column per free variable in left-to-right order (decoded using `resultTypes` or `(tN_tag, tN_value)` pairs for polymorphic variables).
- `"predicate"` (`sql.exists`): `sql` is a SQL boolean expression embedded by the host inside `SELECT c.id FROM (VALUES ...) AS c(id) WHERE <sql>` (or paired `(actor, resource)` `VALUES` when `pairs` is present).

#### `unload` — release a loaded session

Request: `{ "id": "req_3", "op": "unload", "sessionId": "s1" }`
Response: `{ "id": "req_3", "ok": true }`

### 2.2 `--negative-stdio` contract

Request: `{ "id": "neg_1", "policyVd": "<arbitrary/mutated .vd text>" }`
Response:
```json
{
  "id": "neg_1",
  "ok": true,
  "rejected": true,
  "errorName": "ParseError",
  "errorMessage": "..."
}
```
The process must **never** panic, segfault, hang, or exit non-zero on malformed input.

## 3. Normative Lowering Invariants

### 3.1 Semantic equivalence (delegated to `@useverdict/conformance`)
- Every compiled operation must produce the exact canonical result defined by `@useverdict/oracle` and the Lean 4 `verdict-spec` oracle across `level1`, `level2`, and `scenarios`.
- **Default deny & deny dominance:** Under `authorization` profile, `authorize(u, a, r)` holds iff `allow(u, a, r)` holds and `deny(u, a, r)` does not.
- **Cycle termination:** Recursive rules (linear, non-linear, mutual, cross-SCC) over cyclic fact graphs must terminate without infinite loops (`UNION` set deduplication in recursive CTEs).
- **No implicit coercion:** `Document:123`, `123`, `"123"`, and `true` are distinct values and never unify.
- **Exact 64-bit signed integers:** Full `i64` range (`-9223372036854775808` to `9223372036854775807`) without float truncation.
- **Order & duplicate invariance:** Permuting rule order, permuting facts, or duplicating physical table rows must not change query results (except `filter`, which preserves input candidate ordering and multiplicity).

### 3.2 Physical 3VL-to-2VL projection
- **Mapped column `NULL` exclusion:** Any physical row where a mapped column `IS NULL` does not produce a fact for that `@table` mapping (including for wildcard `_` positions in rule bodies).
- **`@where(...)` row filtering:** Supports `== null`, `!= null`, `==`, `!=`, `<`, `<=`, `>`, `>=`, `and`, `or`, parentheses, quoted column identifiers, scalar literals, and inlined `const $name`. Comparisons against non-null values exclude `NULL` rows.
- **Multi-table & `@context` unions:** Multiple `@table` mappings and `@context` facts for the same predicate union cleanly under set semantics.
- **Unassigned `$globals`:** Evaluating an operation whose reachable rules reference an unassigned runtime variable must fail closed with an error; unreachable unassigned `$globals` must not fail an unrelated query.

### 3.3 Single-query, determinism, and template caching
- **Single parameterized SQL statement:** Each non-static operation compiles to one SQL statement (no multi-round-trip waterfalls).
- **Determinism:** Identical policy, schema, dialect, and query shape must produce byte-identical SQL and parameter order across runs (never depend on randomized hash-map iteration).
- **Value-independent caching:** Reusing a loaded `sessionId` across sequential `requests[]` with different actors, resources, `$globals`, or `@context` facts must never leak stale values or mis-bind parameter slots.

### 3.4 PostgreSQL lowering invariants (Milestones M1–M3)
- **Native physical columns on homogeneous schemas:** Columns mapped as `uuid`, `integer`, `bigint`, `boolean`, `text`/`varchar`, `timestamptz`, `timestamptz:s`, and `timestamptz:ms` must compare and join natively (`$N::uuid`, bare indexed columns, native `WITH RECURSIVE` working columns) with zero `to_jsonb(...)` boxing and zero `::text` casts blocking B-tree indexes.
- **Safe heterogeneous fallback:** When one logical slot legitimately combines mixed physical types (e.g., `uuid` and `text` tables for the same predicate) or polymorphic untyped variables, lowering must remain lossless without PostgreSQL type errors or cross-type coercion.
- **Non-UUID input safety:** Passing a non-UUID identity ID (e.g., `Document:missing`) against a strictly `uuid`-typed column must evaluate safely as non-matching / empty (`staticResult` or false branch) instead of raising PostgreSQL `invalid input syntax for type uuid`.
- **Deterministic text collation:** Native `text`/`varchar` equality and ordering must enforce `COLLATE "C"` semantics.
- **Native array binds:** Prefer `$N::type[]` with `unnest(...)` over per-element expanded `VALUES` lists for `@context` facts and `filter` candidates to keep SQL shape constant and bind counts within budget.
- **Dynamic identity ordering guard:** Reject `<`, `<=`, `>`, `>=` comparisons when operands resolve to identities.

### 3.5 SQLite lowering invariants (Milestone M4)
- **Placeholders & arrays:** Use `?N` placeholders and `json_each(?N)` (passing JSON-encoded arrays) for `@context` and candidate sets.
- **SARGable index seeks:** Expose bare mapped columns so SQLite plans `SEARCH ... USING [COVERING] INDEX` rather than full `SCAN` + `USE TEMP B-TREE FOR DISTINCT` barriers.
- **No silent type coercion:** Keep `integer`, `boolean` (`0`/`1`), `text` (`string`), and `identity` disjoint under `COLLATE BINARY`.
- **Engine ceilings:** Respect SQLite parameter, SQL byte-length, and compound-`SELECT` limits.

## 4. Automated Hill-Climbing Fitness Function (`harness/score.mjs`)

Every candidate implementation is evaluated automatically by `node harness/score.mjs`, which invokes `@useverdict/conformance` with `--require-telemetry` and reports four score tiers:

| Tier | Checks / Metrics | Source |
| --- | --- | --- |
| **1. Semantic correctness** | Pass rate on `scenarios` (19 policies / 38 dialect variants), `level1`, `level2`, and `negative` (zero crashes/panics) | `@useverdict/oracle` (verified against Lean 4 `verdict-spec` & Soufflé) |
| **2. Structural SQL CST gates** | `parse`, `native` (0 boxed ops & 0 typed-column `::text` casts on homogeneous schemas), `recursion` (`WITH RECURSIVE` iff cyclic, count bounded), `cte` (no gratuitous non-recursive CTEs), `identity` (no `SELECT a.* FROM (SELECT ...) AS a`), `binds` (`$N`/`?N` count matches `paramCount` and stays within tight bind budget) | `@useverdict/conformance` `Gates` (`shape.ts`) |
| **3. Physical query-plan gate** | `explain`: 100% `indexScanRatio` on observed scans over bound columns leading a declared B-tree index (`EXPLAIN (FORMAT JSON)` on PG 18; `EXPLAIN QUERY PLAN` on SQLite) | `@useverdict/conformance` `Gates` (`explain.ts`) |
| **4. Efficiency & shape comparison** | `ShapeVector` (`recursiveCteCount`, `nonRecursiveCteCount`, `joinCount`, `unionBranchCount`, `maxSubqueryDepth`, `boxedTermOps`, `typedColTextCasts`, `indexScanRatio`), SQL bytes, DB execution ms, Blood `compileMicros`, and optional head-to-head diff vs `go-pgx` | `harness/score.mjs` |

### 4.1 SQL Quality & Scalability Gates

`harness/score.mjs` extends the fitness function with two suites enforcing emitted-SQL cleanliness and bounded PostgreSQL 18 execution under fan-out:

- `--suite quality`: runs `scenarios` with SQL quality gates evaluated across all emitted SQL statements for the target `--dialect` (`pg` or `sqlite`), plus the PostgreSQL 18 fan-out suite when `--dialect pg`.
- `--suite fanout`: runs the PostgreSQL 18 fan-out suite only (`--dialect pg` required; non-`pg` dialects are rejected).
- `--json`: emits the raw JSON report (including quality metrics, gate verdicts, and fan-out plan metrics) to stdout.
- **Exit status:** both suites exit non-zero on any semantic, conformance, SQL quality, or fan-out gate failure.

The gates below govern observable compiler output and PostgreSQL 18 `EXPLAIN (ANALYZE, FORMAT JSON)` execution; internal IR structure, rewrite pass ordering, and formatting implementation remain compiler choices.

#### SQL quality metrics and gates

All metrics are computed **per emitted SQL statement** across the 19 scenarios (`123` emitted SQL statements per dialect), excluding operations answered via `staticResult` (zero-SQL static decisions).

**Tier 1 — Structural hygiene and formatting gates**

| Metric / Gate | Scope | Threshold | Mode |
| --- | --- | --- | --- |
| **SQL UTF-8 byte length (mean)** | All emitted SQL | Reported (mean bytes) | Informational |
| **Mean subquery depth** | All emitted SQL (`ShapeVector.maxSubqueryDepth`) | `<= 2.2` | Gate |
| **Targeted subquery depth** | `indexed-memberships` `query_0` and `query_1` (`ShapeVector.maxSubqueryDepth`) | `<= 1` each | Gate |
| **Optimization fences** | `OFFSET 0` (PG) / `LIMIT -1` (SQLite) outside recursive CTEs and `sql.exists` semi-joins | `0` | Gate |
| **Redundant `IS NOT NULL`** | Same `WHERE` conjunction combining `col IS NOT NULL` with a strict predicate on that column (`=`, `!=`, `<`, `<=`, `>`, `>=`, or `IN (...)`) | `0` | Gate |
| **Specialized action literal comparisons** | Action literal comparisons remaining after action specialization (for example, `'read' = $N` or `'read' = ?N`) | `0` | Gate |
| **Repeated outer bind filters** | Duplicate bind-filter predicates on an outer query | `0` | Gate |
| **Pass-through wrappers** | `SELECT * FROM (` wrappers | `0` | Gate |
| **Non-recursive `LATERAL`** | `LATERAL (` joins outside recursive forms | `0` | Gate |
| **Boolean `DISTINCT` queries** | Boolean operations emitting `SELECT DISTINCT 1 FROM (` instead of `EXISTS (...)` | `0` | Gate |
| **Dead projection aliases** | Explicit projection aliases in the direct `SELECT` of an `EXISTS` subquery count toward `unprunedBooleans` | `0` | Gate |
| **Unnecessary escape strings** | PostgreSQL `E'...'` literals without a backslash | `0` | Gate |
| **Multiline formatting** | Emitted SQL statements with length `> 80` characters | `100%` multiline | Gate |
| **Table alias hygiene** | `AS a<N>`, `AS preva<N>`, or `AS q` on raw physical tables | `0` | Gate |

**Tier 2 — Compactness gates**

| Metric / Gate | Scope | Threshold | Mode |
| --- | --- | --- | --- |
| **`compactnessBytes`** | Nearest-rank UTF-8 byte length across all emitted SQL statements (`19` scenarios / `123` statements per dialect) | `p95 <= 8000`, `max <= 12000` | Gate |
| **`unionBranches`** | Count of `UNION` and `UNION ALL` separators per emitted SQL statement | `max <= 10` (`mean` reported as informational) | Gate |
| **`repeatedTableRefs`** | References to any single physical table per emitted SQL statement in `FROM`/`JOIN` clauses, excluding CTEs (reports `scenario`, `op`, and `table`) | `<= 4` per physical table per statement | Gate |

#### PostgreSQL 18 fan-out gate (`--suite fanout`)

All fan-out workloads run on PostgreSQL 18 against B-tree-indexed tables that have been populated and `ANALYZE`d before query execution.

| Workload | Indexed graph shape | Checked operations & exact results | Plan row budget |
| --- | --- | --- | --- |
| **Folder hierarchy** | 5,000 indexed folder edges (`root -> 500 -> 4500`); `sub_1` has two leaf children | `alice` on `root`: authorize `leaf_1` -> `true`, authorize `orphan` -> `false`; `bob` on `sub_1`: enumerate -> exact set of `3` | Sum of `Actual Rows` (counted once per plan node) `<= 50` per operation |
| **Group membership (`all_hands`)** | `all_hands` group with 5,000 members, including subgroup `eng` containing `alice` | Authorize `alice` on `handbook` -> `true`; authorize `alice` on `secret` -> `false` | Sum of `Actual Rows` (counted once per plan node) `<= 50` per operation |
| **Case D: Multi-branch lineage point check (`multi-branch-lineage-point-check`)** | 5,000 active users and 5,000 items in `org_1`; 500 suspended users (excluding `alice`); `root` + self item lineage; 5,000 rows each in `item_shares`, `team_roles`, and `team_shares` | Active, unsuspended `alice` in `org_1` checking `view` via direct `viewer`/`editor` share (`editor` on `anc_1` -> `target_1`: `true`), team `member`/`lead` role with `viewer`/`editor` team share (`lead` in `team_1` with `viewer` share on `anc_2` -> `target_2`: `true`), and unshared item (`false`) | Sum of `Actual Rows` (counted once per plan node) `<= 50` per check |

Every fan-out operation must satisfy both invariants simultaneously:

1. Return the exact expected authorization or enumeration result.
2. Keep the sum of `Actual Rows` across the `EXPLAIN (ANALYZE, FORMAT JSON)` plan tree (counting each plan node once) at or below `50`.

### 4.2 Scenario SQL snapshots

`--suite snapshots` compares each scenario’s compiler SQL and parameter counts with the committed files for the selected dialect. Each file lists every operation in request order, including static decisions. Use `--update-snapshots` to regenerate the files after an intended change.

## 5. Vertical Milestones

| Milestone | Scope | Exit gate |
| --- | --- | --- |
| **M0: Bootstrap** | Toolchain, Blood skill, `SPEC.md`, `LANGUAGE.md`, `harness/worker.mjs`, `score.mjs`, stub Blood binary | `blood test && blood check && blood lint` green; `score.mjs` runs end-to-end against stub |
| **M1: Core deductive (PG)** | `.vd` parser/validator, stratification, joins, recursion, `fact_only` negation, `allow`/`deny`, `$globals`, 1:1 PG lowering | `verdict-conformance level1 --dialect pg --seeds 200 --strict` passes |
| **M2: Mapped PG & native plans** | `@table`, `@where`, `NULL` exclusion, multi-table & `@context` (`unnest`), `uuid`/`int4`/`int8`/`bool`/`text`, native columns + B-tree `EXPLAIN` | `scenarios --dialect pg` + `level2 --dialect pg --seeds 200` pass semantics, `native`, and `explain` gates |
| **M3: Full PG parity & hardening** | `sql.exists` (`correlated` + `semi-join` + 2-col), `sql.enumerate`, `filter` order/multiplicity, `timestamptz`/`timestamptz:s`/`ms`, `prove`, hot cache rebinding, `negative` fuzzing | Full `scenarios`, `level2`, and `negative --seeds 500` green; zero CST/EXPLAIN gate failures |
| **M4: Mapped SQLite** | `@database("sqlite")`, `?N`, `json_each`, `COLLATE BINARY`, SARGable `EXPLAIN QUERY PLAN` | `scenarios --dialect sqlite` + `level2 --dialect sqlite --seeds 200` green with `explain` gate |
| **M5: SQL quality & fan-out gates** | Emitted-SQL structural/readability hygiene, subquery depth and predicate cleanup across PostgreSQL and SQLite, and bounded PostgreSQL 18 fan-out execution | `score.mjs --suite quality --dialect pg` (scenarios, Tier 1 SQL quality gates, and PG 18 fan-out cases A–C) and `score.mjs --suite quality --dialect sqlite` (scenarios and Tier 1 SQL quality gates) both exit `0` at M5 |
| **M6: SQL compactness & multi-branch fan-out** | Tier 2 SQL compactness (`compactnessBytes`, `unionBranches`, `repeatedTableRefs`) across PostgreSQL and SQLite and Case D (`multi-branch-lineage-point-check`) bounded PG 18 execution, while preserving all prior gates | All conformance, Tier 1 SQL quality, Tier 2 compactness, and PG 18 fan-out gates (including Case D) pass: `score.mjs --suite quality --dialect pg` and `score.mjs --suite quality --dialect sqlite` both exit `0` |

## Appendix (Non-Normative): Known Database Traps

These recurring database quirks are listed as hazards to watch for, not prescribed fixes:

1. **PostgreSQL `uuid` casts fail at parse/execution time:** Binding `"missing"` to `$1::uuid` raises SQLSTATE `22P02` (`invalid input syntax for type uuid`) even inside an unreachable `AND` branch if PostgreSQL folds the parameter cast first.
2. **PostgreSQL `WITH RECURSIVE` restrictions:** A recursive CTE's recursive term may reference the working table at most once and cannot place it on the nullable side of an outer join or inside a subquery in certain positions (non-linear recursion needs care).
3. **PostgreSQL `SELECT DISTINCT` & `UNION` type resolution:** All branches of a `UNION` must resolve compatible column types; mixing `uuid` and `text` in one union without an explicit common representation fails at prepare time.
4. **JavaScript `Number` precision vs. `int64`:** Values outside `±(2^53 - 1)` corrupt if decoded as JS floats; always transmit `int64` as decimal strings over JSON.
5. **SQLite dynamic typing & `UNION` limits:** SQLite compares `1 = '1'` differently depending on column affinity and enforces `SQLITE_MAX_COMPOUND_SELECT` (default 500) on chained `UNION`s.
