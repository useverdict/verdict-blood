# Verdict SQL Compiler Specification

This specification defines the **observable behavioral contract** and **automated hill-climbing fitness function** for a clean-room Verdict logic-to-SQL compiler implemented in Blood (`verdict`).

Internal compiler architecture—AST layout, intermediate representations, pass ordering, optimization algorithms, and cache data structures—is deliberately unconstrained. Any Blood-idiomatic design that satisfies the compile boundary, lowering invariants, and conformance gates below is valid.

## 1. Scope and System Boundary

Verdict compiles declarative `.vd` policies (defined in [`LANGUAGE.md`](LANGUAGE.md)) and query/authorization requests directly into single-statement parameterized SQL targeting **PostgreSQL** and **SQLite**.

```text
  @useverdict/conformance (Lean 4 / @useverdict/oracle + CST & EXPLAIN Gates)
          │  NDJSON SemanticBundle (stdio)
          ▼
  harness/worker.mjs (Node host: provisions PG 18 / SQLite tables, executes SQL, collects EXPLAIN)
          │  NDJSON Compiler Protocol (stdio)
          ▼
  bin/verdict-stdio (Pure Blood binary: .vd parser, validator, SQL compiler, template cache)
```

- **In scope (Blood binary, C shared library, and WebAssembly module):** `.vd` lexing, parsing, static validation, negative malformed-input rejection, authorization profile composition (`authorize = allow and not deny`), policy introspection (`describe`), deductive and physical SQL compilation, session-scoped template caching, typed parameter binding extraction, proof witness decoding, and the C shared library (`cdylib`) and WebAssembly (`wasm32`) ABIs.
- **Out of scope (Blood binary, C shared library, and WebAssembly module):** Database drivers or connection pools (owned by `harness/worker.mjs` or host-language bindings), AOT client code generation, host-SQL `.sql` template rewriting (`sqlgen`), and server/serverless runtimes.

## 2. Compile Boundary (Blood NDJSON Stdio Protocol)

The compiled binary `bin/verdict-stdio` supports two mutually exclusive CLI flags:

- `verdict-stdio --compile-stdio` — persistent session-based compiler over line-delimited JSON on stdin/stdout.
- `verdict-stdio --negative-stdio` — malformed-`.vd` validator over line-delimited JSON on stdin/stdout.

Stdout must contain **only** one JSON object per response line; diagnostics or debug logs go to stderr.

### 2.1 `--compile-stdio` commands

Every request has a string `id` and string `op` (`"load"`, `"describe"`, `"frontend"`, `"compile"`, `"inspectOptimized"`, `"decodeProof"`, or `"unload"`). Every response echoes `id` and sets `ok: true` or `ok: false`.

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
- `hostMode` (optional string, default `""`): controls frontend validation and physical-mapping handling for the loaded policy:
  - `""` (omitted or empty): legacy default mode; preserves existing behavior (`@database(...)` optional, physical `@table(...)` mappings validated and emitted).
  - `"mapped"`: requires a root-level `@database(...)` directive in `policyVd`; when the request also specifies `dialect`, `@database(...)` must match the requested `dialect` (missing or mismatched `@database(...)` fails with `COMPILE_ERROR`). Each predicate declaration requires `@table(...)` or `@context`. The compiler validates column types, primary keys, and row filters.
  - `"managed"`: rejects physical mappings (`@database(...)`, `@table(...)`, `@primary_key(...)`, `@where(...)`) with `COMPILE_ERROR` unless `ignoreDatabaseDirectives` is `true`.
  - `"test"`: accepts policies with or without physical mappings and ignores physical mapping validation.
  - Any other non-empty `hostMode` value fails with `COMPILE_ERROR`.
- `ignoreDatabaseDirectives` (optional boolean, default `false`): when `true` under `hostMode: "managed"`, accepts database directives and skips physical mapping validation. The compiler still validates predicate signatures and uses `@database(...)` to select the dialect.
- `synthesizeUndeclaredFacts` (optional boolean, default `false`): when `true`, registers undeclared rule-body predicates (arities 1–3) as base fact predicates with untyped positions during validation instead of rejecting them as unknown predicates.

Response (success):
```json
{ "id": "req_1", "ok": true, "compileMicros": 420 }
```

Response (error):
```json
{ "id": "req_1", "ok": false, "error": { "code": "COMPILE_ERROR", "message": "..." } }
```

#### `inspectOptimized` — inspect the logical program before SQL lowering

Request:
```json
{
  "id": "req_inspect",
  "op": "inspectOptimized",
  "sessionId": "s1",
  "contextFacts": [],
  "contextModes": {}
}
```

- `contextFacts` (optional): uses the same format as `compile`. Under the default `"dynamic"` mode, an invariant referencing a `@context` predicate is active only when every referenced `@context` predicate has at least one fact in `contextFacts`. The compiler uses active assumptions to simplify rules and proof witnesses without checking the database; the host or database must enforce them.
- `contextModes` (optional): object mapping `"<predicate>"` or `"<predicate>/<arity>"` to `"dynamic"` (default), `"present"`, or `"absent"`. Unknown or non-`@context` keys, conflicting bare vs. arity-qualified modes, and unknown mode values fail with `COMPILE_ERROR`. Marking a predicate `"present"` activates `@context`-conditioned `@data_invariant`s without requiring `contextFacts` (when `contextFacts` is non-empty, `"present"` predicates must also have `>= 1` matching fact). Marking a predicate `"absent"` fails with `COMPILE_ERROR` if `contextFacts` contains `>= 1` matching fact, disables `@context`-conditioned invariants referencing that predicate, omits `@context` mapping arms (retaining `@table` arms on hybrid predicates), and emits a contradictory ground rule (`if 1 = 2;`) for pure-`@context` predicates to preserve their signatures in `optimizedVd`.
- `templateOnly` (optional boolean, default `false`): skips `contextFacts` type validation when `contextFacts` is empty (`contextFacts` is validated whenever non-empty).

Response (success):
```json
{
  "id": "req_inspect",
  "ok": true,
  "optimizedVd": "@database(\"postgres\")\n@profile(\"authorization\")\n...",
  "optimizations": [
    {
      "kind": "self_join_elide",
      "predicate": "visible",
      "rationale": "Each document has one owner",
      "invariantIndex": 0,
      "assumption": {
        "id": "unique_owner",
        "label": "unique_owner",
        "rule": "assume o1 = o2 if doc_org(d, o1) and doc_org(d, o2)",
        "rationale": "Each document has one owner"
      }
    }
  ],
  "compileMicros": 18
}
```

- `optimizedVd`: self-contained `.vd` policy using public predicate names. In managed and test modes, it includes logical declarations without physical database directives. Under the `"authorization"` profile, `inspectOptimized` preserves the `authorize` decision (a direct query on `deny` compiles without pruning `deny` against `allow`).
- `optimizations`: array of `OptimizationEvent` records fired during logical simplification (always present on `inspectOptimized`, even when `[]`). Each record has:
  - `kind`: one of the 8 rewrite kinds:
    - `"egd_unify"` — equality unification from an equality-generating invariant
    - `"self_join_elide"` — duplicate base-atom self-join removed after unification
    - `"branch_cull"` — contradictory rule arm eliminated
    - `"deny_prune"` — `deny` rule proven disjoint from all `allow` rules
    - `"tgd_elide"` — redundant base-table atom implied by surviving premises
    - `"union_subsume"` — non-recursive rule arm subsumed by another arm for the same predicate
    - `"context_elide"` — unary `@context` atom implied by surviving premises when the context predicate is non-empty
    - `"distinct_elide"` — `SELECT DISTINCT` omitted during SQL planning on a single-arm `@primary_key`-mapped query whose projected output and bound inputs uniquely determine every scanned primary key via `@primary_key` and equality invariants
  - `predicate`: public predicate name of the affected rule head.
  - `rationale`: rationale string from the invariant (`""` when omitted).
  - `invariantIndex`: 0-based index in specialized invariant order.
  - `assumption`: `{ "id", "label"?, "rule", "rationale"? }` (`label` and `rationale` omitted when empty), matching the corresponding `describe.dataInvariants` source metadata.

Successful `compile` responses (including `staticResult`, `sql: "FALSE"`, and cache hits) include the same `optimizations` array whenever at least one rewrite fired, and omit `optimizations` when no rewrites fired.

#### `describe` — introspect metadata for a loaded session

Request:
```json
{ "id": "req_desc", "op": "describe", "sessionId": "s1" }
```

Response (success):
```json
{
  "id": "req_desc",
  "ok": true,
  "protocolVersion": 1,
  "dialect": "postgres",
  "profile": "authorization",
  "tables": [
    {
      "tableName": "members",
      "predicate": "member",
      "columns": [
        { "name": "user_id", "sqlType": "uuid" }
      ],
      "primaryKey": "user_id"
    }
  ],
  "contextPredicates": [
    {
      "predicate": "token_group",
      "argumentTypes": ["User", "Group"]
    }
  ],
  "globals": [
    { "name": "now", "type": "int" }
  ],
  "predicates": ["allow", "authorize", "deny", "member", "token_group"],
  "entityTypes": ["Document", "Group", "User"],
  "actions": ["read", "write"],
  "predicateSignatures": [
    { "predicate": "allow", "arity": 3, "signatures": [["User", "string", "Document"]] },
    { "predicate": "authorize", "arity": 3, "signatures": [["User", "string", "Document"]] },
    { "predicate": "deny", "arity": 3, "signatures": [["User", "string", "Document"]] },
    { "predicate": "member", "arity": 1, "signatures": [["User"]] },
    { "predicate": "token_group", "arity": 2, "signatures": [["User", "Group"]] }
  ],
  "authorizations": [
    { "actorType": "User", "resourceType": "Document", "actions": ["read", "write"], "openAction": false }
  ],
  "dataInvariants": [
    {
      "id": "disjoint_token_member",
      "label": "disjoint_token_member",
      "rule": "assume not (member(u) and token_group(u, g))",
      "rationale": "external tokens exclude local membership",
      "predicates": ["member", "token_group"],
      "contextPredicates": ["token_group"]
    }
  ],
  "compileMicros": 12
}
```
- `protocolVersion`: integer wire protocol version (`1`).
- `dialect`: `"postgres"` or `"sqlite"`.
- `profile`: `"authorization"` or `"general"`.
- `tables`: mapped `@table` declarations with `tableName`, `predicate`, ordered `columns` (`{ name, sqlType }`), and optional `primaryKey` (included only when `@primary_key("...")` is declared on that mapping).
- `contextPredicates`: `@context` predicate declarations with `predicate` and `argumentTypes`.
- `globals`: declared `$name` runtime bindings with `name` and logical `type`.
- `predicates`, `entityTypes`, `actions`: deterministically sorted string arrays reflecting public policy symbols (unaffected by internal specialization).
- `predicateSignatures`: deterministically sorted array of `{ predicate, arity, signatures }` entries for public predicates (unaffected by internal specialization). Each entry's `signatures` is a sorted list of argument-type tuples using `"any"` for untyped positions; under the `"authorization"` profile, `authorize` derives its signatures from `allow`.
- `authorizations`: deterministically sorted array of `{ actorType, resourceType, actions, openAction }` entries grouped by `(actorType, resourceType)` from `allow` rules, with sorted literal `actions` and boolean `openAction` (`true` when an `allow` rule accepts a non-literal/variable action). Always `[]` under the `"general"` profile.
- `dataInvariants`: array of `{ id, label?, rule, rationale?, predicates, contextPredicates }` entries for `@data_invariant` declarations in source declaration order (`[]` when none are declared). Each declaration appears once, deduplicated across disjunctive premise branches and specialized predicate variants: `id` is the statement label or 1-based `#assume_<k>` ordinal across all top-level `assume` statements, `label` and `rationale` are omitted when empty, `rule` is the canonical pre-specialization `assume ...` text, `predicates` is the sorted list of referenced public predicate names, and `contextPredicates` is the sorted list of referenced `@context` predicate names (distinguishing `@context` overloads from non-context overloads of the same predicate).
- **Managed and test host modes:** When a session is loaded with `hostMode: "managed"` or `hostMode: "test"`, `describe` reports logical `predicateSignatures`, `predicates`, `entityTypes`, `actions`, `globals`, `authorizations`, and `contextPredicates`, emits an empty `tables: []` array, and resolves `dialect` using the existing dialect rules (`"postgres"` or `"sqlite"`).

#### `frontend` — parse, validate, and describe without creating a session

Validates a policy and returns the `describe` response envelope directly without storing a session or requiring `sessionId`.

Request:
```json
{
  "id": "req_fe",
  "op": "frontend",
  "dialect": "postgres",
  "profile": "authorization",
  "hostMode": "managed",
  "ignoreDatabaseDirectives": false,
  "synthesizeUndeclaredFacts": false,
  "policyVd": "declare member(User, Document);\nallow(u: User, \"read\", d: Document) if member(u, d);"
}
```
- Accepts the same policy and frontend-mode fields as `load` (`policyVd`, optional `dialect`, `profile`, `tables`, `contextPredicates`, `hostMode`, `ignoreDatabaseDirectives`, `synthesizeUndeclaredFacts`).
- On success, returns the same JSON envelope as `describe` (`id`, `ok: true`, `protocolVersion`, `dialect`, `profile`, `tables`, `contextPredicates`, `globals`, `predicates`, `entityTypes`, `actions`, `predicateSignatures`, `authorizations`, `dataInvariants`, `compileMicros`). Under `"managed"` and `"test"` host modes, `tables` is `[]`, logical signatures and `contextPredicates` are populated, and `dialect` follows the existing resolution rules.
- On parse or validation failure, returns `{ "id": "...", "ok": false, "error": { "code": "COMPILE_ERROR", "message": "..." } }`.

#### `compile` — compile one operation against a loaded session

Request (`authorize` example):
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
  }
}
```

Request (`sql.isAuthorized` example with `sqlContext` and boolean `correlated`):
```json
{
  "id": "req_3",
  "op": "compile",
  "sessionId": "s1",
  "requestId": "r0",
  "runtimeBindings": { "now": { "kind": "int", "value": "1735000000" } },
  "contextFacts": [],
  "operation": {
    "id": "op_exists",
    "kind": "sql.isAuthorized",
    "actor": { "kind": "identity", "entityType": "User", "id": "00000000-0000-0000-0000-000000000001" },
    "action": "read",
    "correlated": true
  },
  "sqlContext": {
    "startParameter": 2,
    "outerColumn": "d.id",
    "outerPhysicalType": "uuid",
    "outerActorColumn": "d.actor_id",
    "outerActorPhysicalType": "uuid"
  }
}
```

`sqlContext` defaults when omitted: `startParameter` (`1`), `outerTable` (`""`), `useSearchPath` (`false`), `outerColumn` (`"c.id"`), `outerPhysicalType` (`"text"`), `outerActorColumn` (`"c.actor_id"`), `outerActorPhysicalType` (`"text"`).

Supported `operation.kind` values match `@useverdict/oracle` `BundleOperation`:
- `"authorize"` (`actor`, `action`, `resource`, optional `mode`) -> boolean decision.
- `"enumerate"` (`actor`, `action`, `resourceType`, optional `mode`) -> set of matching `GroundValue` resources. `resourceType` is a policy type name: an entity type (such as `"Document"`) or a primitive logical type (`"int"`, `"boolean"`, `"string"`, `"timestamptz"`—note `"boolean"`, matching policy declarations and `describe`, rather than the `"bool"` wire `GroundValue` kind).
- `"filter"` (`actor`, `action`, `candidates[]`, optional `mode`) -> subset of `candidates` preserving input order and multiplicity.
- `"query"` (`predicate`, optional `relation`, `args[]` of `{ bound }` or `{ free, typeName? }`) -> set of ground tuples for the free variables in left-to-right order.
- `"sql.isAuthorized"` (`actor`, `action`, `correlated` (JSON boolean, default `false`), optional `resourceType`, `mode`, `pairs`, `fragments`, `candidateDomain`) -> composable SQL boolean predicate referencing `sqlContext.outerColumn` (and `outerActorColumn` for 2-column `pairs` correlation), starting parameter numbering at `sqlContext.startParameter`. When `correlated` is `true`, emits a correlated `EXISTS (...)` subquery; when `false`, emits a semi-join predicate (`COALESCE(outer IN (...), FALSE)` on PostgreSQL; `EXISTS (SELECT 1 FROM (...) AS permitted WHERE permitted.v0 = outer ...)` on SQLite). Passing a non-boolean for `correlated` fails with `INVALID_JSON`.
  - **Outer-row root elision (`sqlContext.outerTable`):** When `outerTable` is non-empty, `sql.isAuthorized` rejects `pairs` (`COMPILE_ERROR`), forces correlated `EXISTS (...)` lowering, and validates the host assertion before rule pruning (even if the action prunes all rules): `outerTable` must be an unqualified or `schema.table` SQL identifier, `outerColumn` must have the form `alias.column` (with a plain or double-quoted column identifier), and at least one `@table(...)` mapping must match `outerTable`, declare `@primary_key("<column>")` for that column, and match both the logical resource type and `outerPhysicalType`. When `useSearchPath` is `false` (default), unqualified table names match `"public.<table>"`; when `useSearchPath` is `true`, `outerTable` and `@table(...)` must match verbatim. During lowering, matching `@table(...)` scans whose primary-key position is bound directly to the original outer key reference `<alias>.<column>` directly instead of re-scanning the table, while retaining mapped-column `IS NOT NULL` checks, literal-argument equalities, and `@where(...)` filters on the outer alias; other hops (such as foreign-key joins or recursive working-table bindings) continue to scan the table normally.
- `"sql.authorizedIds"` (`actor`, `action`, `resourceType`, `candidateDomain`, optional `mode`) -> composable SQL query returning one column (`v0` / `resultColumn`) of authorized resource values.
- `"prove"` (`predicate`, optional `relation`, `terms[]`) -> boolean plus grounded proof witness (`{ kind: "proof", value, steps, assumptions? }`).
- `"auditInvariant"` (`invariantId`) -> violation-check query for the declared `@data_invariant` matching `invariantId` (`Assumption.id` from `describe.dataInvariants`). Compiles the logical negation (`∃ vars. ¬B_1 ∨ ... ∨ ¬B_K`) directly against unoptimized base mappings (`@table` + `@where` + mapped-column `IS NOT NULL`, plus `@context` when referenced) without installing `@data_invariant` assumptions as optimization dependencies, into a single runnable `SELECT 1 AS v0 ... LIMIT 1` statement (combining multiple specialized or disjunctive branches with `UNION ALL`). Returns `resultKind: "tuples"` and `resultTypes: []` (or `staticResult: { "kind": "tuples", "tuples": [] }` when statically unsatisfiable) with no `optimizations` metadata. Fails with `COMPILE_ERROR` if `invariantId` is empty or unknown; pure-table invariants require empty `contextFacts` and empty `contextModes` (emitting zero context parameters), while `@context`-dependent invariants require every referenced `@context` predicate to have `>= 1` matching fact in `contextFacts` at runtime (or `templateOnly: true` with `contextModes` set to `"present"`), failing with `COMPILE_ERROR` when omitted or marked `"absent"`.

**`@context` modes and cardinality cache isolation (`contextModes`):**
- Optional top-level object on `compile` and `inspectOptimized` mapping `"<predicate>"` (all `@context` arities of that public predicate) or `"<predicate>/<arity>"` to `"dynamic"` (default), `"present"`, or `"absent"`.
- **Validation:** Unknown or non-`@context` keys, conflicting bare vs. arity-qualified modes, or unknown mode values fail with `COMPILE_ERROR`. Runtime `compile` (`templateOnly: false`) fails closed with `COMPILE_ERROR` when a `"present"` predicate has `0` matching `contextFacts` or an `"absent"` predicate has `>= 1` matching `contextFacts`. `inspectOptimized` (and `templateOnly: true` when `contextFacts` is non-empty) also rejects `"absent"` with `>= 1` matching `contextFacts`.
- **Lowering and caching:**
  - `"dynamic"` (default): includes each `@data_invariant`-referenced `@context` predicate's `contextFacts` cardinality bucket (`"0"`, `"1"`, or `"many"`, or `"0"` during `templateOnly: true`) in the session template cache key so empty, singleton, and multi-fact requests never collide and context-gated invariants activate only when all referenced `@context` predicates are non-empty.
  - `"present"`: activates `@context`-conditioned `@data_invariant`s during `templateOnly: true` and `inspectOptimized`, and uses `"present"` in the cache key so a warmed `templateOnly: true` template is shared with runtime requests supplying `>= 1` matching `contextFacts` under the same `contextModes`.
  - `"absent"`: disables `@context`-conditioned invariants referencing that predicate, prunes `@context` mapping arms and their array bind parameters (`unnest` / `json_each`) while retaining `@table` arms on hybrid predicates, short-circuits pure-`@context` queries to `staticResult`, and isolates cache entries by including non-`"dynamic"` `contextModes` entries in the session template cache key.

**Action compilation mode (`operation.mode`):**
- Accepted values are `""` (default), `"specialized"`, and `"shared"`; any other value is rejected with `COMPILE_ERROR`.
- On the five authorization operations (`authorize`, `enumerate`, `filter`, `sql.isAuthorized`, `sql.authorizedIds`), `""` and `"specialized"` specialize the compiled SQL template to `operation.action` and include `action` in the session template cache key.
- `"shared"` compiles an action-parameterized SQL template with a `"text"` action bind and excludes `operation.action` from the template cache key so subsequent requests with different actions hit the same cached template and rebind the action parameter.

**Template-only compilation (`templateOnly`):**
- Optional top-level boolean on `compile` requests (default `false`), supported identically across stdio, C (`cdylib`), and WebAssembly (`wasm32`).
- When `true`, compiles or hits the same session template cache without requiring concrete runtime values:
  - Accepts type-only descriptors in operation inputs, including `{ "kind": "identity", "entityType": "..." }` without `id` and scalar descriptors without `value`.
  - Makes `operation.action` optional when `operation.mode` is `"shared"`.
  - Does not require `runtimeBindings` or `contextFacts` values.
  - Still returns `staticResult` for statically unsatisfiable operations.
  - Emits each `params[]` entry with `kind` and `origin`, omitting `value`.
- When `false` (default runtime compilation), each `params[]` entry includes `kind`, `origin`, and `value`.

Response (success — SQL plan):
```json
{
  "id": "req_2",
  "ok": true,
  "cacheHit": true,
  "sql": "SELECT EXISTS (...) AS allowed",
  "params": [
    { "kind": "uuid", "origin": { "source": "actor" }, "value": "00000000-0000-0000-0000-000000000001" }
  ],
  "resultKind": "boolean",
  "resultTypes": ["Document"],
  "compileMicros": 35
}
```
(`resultColumn` is optional and omitted by the compiler; value projections default to `"v0"` or the first column.)

Response (success — static zero-query decision, e.g., provably empty or non-UUID input against a strictly `uuid` column):
```json
{
  "id": "req_2",
  "ok": true,
  "staticResult": { "kind": "boolean", "value": false },
  "compileMicros": 12
}
```
When `staticResult` is present, `sql`, `params`, `resultKind`, and `resultTypes` are omitted (`cacheHit` is included, and `optimizations` is included when at least one rewrite fired). Its shape matches the operation's empty result:
- `authorize`: `{"kind":"boolean","value":false}`
- `enumerate`, `filter`, `sql.authorizedIds`: `{"kind":"values","values":[]}`
- `query`, `auditInvariant`: `{"kind":"tuples","tuples":[]}`
- `prove`: `{"kind":"proof","value":false,"steps":[]}`
- `sql.isAuthorized`: an unsatisfiable policy template returns `{"sql":"FALSE","params":[],"resultKind":"predicate","resultTypes":[...]}` so it remains directly embeddable in SQL; however, if a scalar parameter (such as `actor`) fails `uuid` validation against a strictly `uuid`-typed column, `compile` short-circuits with `staticResult: {"kind":"values","values":[]}` instead of `sql` (hosts should check `staticResult` before reading `sql` and treat it as `FALSE` / zero matches).

Response (success — explicitly unsupported operation):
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

**Parameter origins (`params[].origin`):**

Every `params[]` entry includes an `origin` object identifying which request input supplies that bind slot (both in runtime plans and when `templateOnly: true`):

| `origin` object | Source input |
| --- | --- |
| `{ "source": "actor" }` | `operation.actor` |
| `{ "source": "action" }` | `operation.action` (emitted in `"shared"` mode) |
| `{ "source": "resource" }` | `operation.resource` |
| `{ "source": "candidates" }` | `operation.candidates` or `operation.candidateDomain` (typed array on PostgreSQL; JSON-encoded array string with `kind: "json"` on SQLite) |
| `{ "source": "arg", "index": <u64> }` | 0-based bound argument in `operation.args` (`query`) or `operation.terms` (`prove`) |
| `{ "source": "global", "name": "<name>" }` | Entry in `runtimeBindings` (`name` omits the leading `$`) |
| `{ "source": "context", "predicate": "<name>", "arity": <u64>, "column": <u64> }` | 0-based column `column` across `contextFacts` matching `(predicate, arity)` (typed array on PostgreSQL; JSON-encoded array string with `kind: "json"` on SQLite) |

**Result decoding contract (`resultKind`):**
- `"boolean"` (`authorize`): `authorize` emits `SELECT EXISTS (...) AS allowed`, which returns 1 row whose first column (`allowed`) is a boolean (`true`/`false` in PostgreSQL; `1`/`0` in SQLite). Decode as `false` when 0 rows are returned or the first column is null/falsy (`false`, `0`, `"f"`, `"false"`, `"0"`), and `true` only when a row is returned and its first column is truthy (`true`, non-zero integer `1`, `"t"`, `"true"`, `"1"`). Do not treat row presence alone (`>= 1` row) as `true` without inspecting the column value.
- `"values"` (`enumerate`, `filter`, `sql.authorizedIds`): query returns rows with the projected value column (`t0_value`, `resultColumn` if present, `"v0"`, or column 0), decoded according to `resultTypes[0]` (or `t0_tag` if mixed/tagged). Identities are values carrying an entity type in `resultTypes` (or `t0_tag`); the current compiler never emits `"identities"` as `resultKind`. For `filter`, the host preserves candidate order and multiplicity matching the returned allowed set (or returned `candidate_index` column).
- `"tuples"` (`query`, `auditInvariant`): for `query`, returns one column per free variable in left-to-right order (decoded using `resultTypes` or `(tN_tag, tN_value)` pairs for polymorphic variables). For `auditInvariant`, emits `SELECT 1 AS v0 ... LIMIT 1` with `resultTypes: []`: `0` rows (`tuples: []`) indicates zero violations, and `1` row (`[{"v0": 1}]`) indicates at least one violating database state.
- `"proofEdges"` (`prove`): pass the complete row set to `decodeProof` or `verdict_decode_proof`.
- `"predicate"` (`sql.isAuthorized`): `sql` is a SQL boolean expression embedded by the host inside `SELECT c.id FROM (VALUES ...) AS c(id) WHERE <sql>` (or paired `(actor, resource)` `VALUES` when `pairs` is present).

#### Proof results

For a dynamic `prove`, the compiler returns `resultKind: "proofEdges"` and one SQL statement. A static miss still returns the final proof directly in `staticResult`.

The statement returns at most one matching goal per compiled alternative and all derivations for the planned walks when any goal matches. Each row has two columns. `vertex` is null for a matching goal and an opaque string for a derived fact. `premises` is an ordered JSON array (JSON text on SQLite or a JSON array or string on PostgreSQL). Each item in `premises` is one of:

- **Vertex reference:** a non-empty string `<walk_alias>:<json_key>`, where `<json_key>` is a JSON array of native values cast to text (with the branch number as the first array element for mutual recursion).
- **Grounded fact tuple:** `[predicate, type, value, ...]` with a non-empty predicate name and one type/value pair per argument. Types are entity names or scalar types; integer values are decimal strings.
- **Assumption premise (reserved empty predicate):** `["", "<assumption-json>"]` (citation-only) or `["", "<assumption-json>", [predicate, type, value, ...]]` (assumed fact). Element `0` is the reserved empty string `""`. Element `1` is a JSON string encoding an assumption metadata object:
  ```json
  { "id": "unique_owner", "label": "unique_owner", "rule": "assume x = y if owner(d, x) and owner(d, y)", "rationale": "Each document has one owner" }
  ```
  `id` (the statement label, or `#assume_<k>` for the 1-based top-level `assume` ordinal including bare `assume` statements) and `rule` (canonical pre-specialization `assume ...` text) are required and non-empty; `label` is omitted when unlabeled, and `rationale` is omitted when empty. When element `2` is present, it is a grounded fact tuple in the same format as a regular fact premise, and its decoded step carries `"assumedBy": "<assumption.id>"`.

A miss or denial returns zero rows. A goal with empty premises (or only citation-only assumption premises) represents a successful decision without positive fact steps.

**Derivation selection, deduplication, and deterministic tie ordering:**

- **Walk BFS:** For each walk, start breadth-first search at derivations without a reference to the same walk. Follow links from premises to heads, choosing the first depth and breaking ties by the lexicographically smallest premise-order serialization in UTF-16 code unit order.
- **Premise-order key:** For any premise sequence, serialize each premise's compact JSON key (vertex string, grounded fact tuple, or 2-element citation tuple; for a 3-element assumed fact, the inner grounded fact tuple's compact JSON), followed immediately by the compact JSON of its assumption object when present, joined as a compact JSON array `[...]`. Comparing these strings in UTF-16 code unit order breaks ties deterministically across both facts and assumption citations.
- **Goal expansion (first fact wins):** Expand vertex references left-to-right in premise order and retain each distinct fact key at its first occurrence. Because a 3-element assumed fact shares its deduplication key with the plain grounded fact tuple, an earlier direct fact suppresses a later assumed copy (and vice versa).
- **Goal selection:** Prefer the goal with the shortest nonempty `steps` count (citation-only assumptions do not count toward `steps`). Break ties—including among zero-step decision goals—by the lexicographically smallest premise-order serialization of the expanded retained premises in UTF-16 code unit order.
- **Proof output:** Return `{ "kind": "proof", "value": true|false, "steps": [...], "assumptions"?: [...] }`, where `value` is `true` iff at least one goal row exists, each step is `{ "predicate", "terms", "assumedBy"? }`, and `assumptions` lists unique assumption objects in order of first use within the **winning** derivation only (`assumptions` is omitted when empty). Selected derivations cite assumptions from equality unification (`egd_unify`), self-join elision (`self_join_elide`), TGD/context elision (`tgd_elide`, `context_elide`), and pruned `deny` rules (`deny_prune` or culled `deny` branches on `authorize` proofs, including empty-step decision proofs with `steps: []`).

#### `decodeProof` — assemble a witness without a session

`decodeProof` (and the stateless C/WebAssembly export `verdict_decode_proof`) requires no session handle. Send every SQL row as an object with both `vertex` and `premises`. A string in `premises` must encode the same array that a driver may return directly. The decoder returns the proof in `result`. Each step has a `predicate`, a `terms` array of grounded values in argument order, and an optional `assumedBy` string referencing an entry in top-level `assumptions` (omitted when empty).

```json
{
  "id": "p1",
  "op": "decodeProof",
  "rows": [
    {
      "vertex": null,
      "premises": [
        ["edge", "int", "1", "int", "2"],
        ["", "{\"id\":\"via_edge\",\"label\":\"via_edge\",\"rule\":\"assume linked(x, y) if edge(x, y)\",\"rationale\":\"edge coverage\"}", ["linked", "int", "1", "int", "2"]],
        ["", "{\"id\":\"#assume_2\",\"rule\":\"assume not (linked(x, y) and blocked(x))\"}"]
      ]
    }
  ]
}
```

```json
{
  "id": "p1",
  "ok": true,
  "result": {
    "kind": "proof",
    "value": true,
    "steps": [
      {
        "predicate": "edge",
        "terms": [{ "kind": "int", "value": "1" }, { "kind": "int", "value": "2" }]
      },
      {
        "predicate": "linked",
        "terms": [{ "kind": "int", "value": "1" }, { "kind": "int", "value": "2" }],
        "assumedBy": "via_edge"
      }
    ],
    "assumptions": [
      {
        "id": "via_edge",
        "label": "via_edge",
        "rule": "assume linked(x, y) if edge(x, y)",
        "rationale": "edge coverage"
      },
      {
        "id": "#assume_2",
        "rule": "assume not (linked(x, y) and blocked(x))"
      }
    ]
  }
}
```

The C and WebAssembly `verdict_decode_proof` exports take the same request with optional `id` and `op` and no session handle. Invalid JSON, malformed rows, malformed assumption premises (wrong tuple length, invalid assumption JSON string, empty `id` or `rule`, or invalid grounded tuple), and missing derivations during expansion return `INVALID_JSON` with `ok: false`. The exports return status `-2` when the error fits in the output buffer and `1` with the required length otherwise.

#### `unload` — release a loaded session

Request: `{ "id": "req_3", "op": "unload", "sessionId": "s1" }`
Response: `{ "id": "req_3", "ok": true }`

### 2.2 `--negative-stdio` contract

Request: `{ "id": "neg_1", "policyVd": "<arbitrary/mutated .vd text>" }`

Optional validation fields matching `load` (`profile`, `dialect`, `hostMode`, `ignoreDatabaseDirectives`, `synthesizeUndeclaredFacts`) are also accepted so callers can test malformed or mode-incompatible policies under a specific host mode. Omitting them preserves legacy default validation.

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

### 2.3 C Shared Library ABI (`cdylib`)

In addition to the NDJSON stdio binary, the compiler builds as a native C shared library with a generated header:

```sh
blood build verdict.cabi --dev --emit cdylib --emit-header bin/verdict.h --rt-prefix verdict_rt -o bin/libverdict.so
```

(Use `.dylib` on macOS.)

**Exported C functions** (slices lower to `(ptr, size_t)` pairs; scalar out-parameters lower to non-null pointers):

- `uint32_t verdict_protocol_version(void)` — returns the protocol version (`1`).
- `int32_t verdict_session_load(const uint8_t *req_json_ptr, size_t req_json_len, uint64_t *out_handle, uint8_t *out_buf_ptr, size_t out_buf_len, uint64_t *out_len)`
- `int32_t verdict_decode_proof(const uint8_t *req_json_ptr, size_t req_json_len, uint8_t *out_buf_ptr, size_t out_buf_len, uint64_t *out_len)`
- `int32_t verdict_session_compile(uint64_t handle, const uint8_t *req_json_ptr, size_t req_json_len, uint8_t *out_buf_ptr, size_t out_buf_len, uint64_t *out_len)`
- `int32_t verdict_session_describe(uint64_t handle, uint8_t *out_buf_ptr, size_t out_buf_len, uint64_t *out_len)`
- `int32_t verdict_session_free(uint64_t handle)`

**Status codes:**
- `0`: success (`*out_len` bytes written to `out_buf`).
- `1`: output buffer too small; retry with at least `*out_len` bytes (on `verdict_session_load`, no handle is leaked).
- `-1`: invalid, freed, or busy session handle.
- `-2`: invalid request JSON or compiler error (JSON error written to `out_buf` when space permits).
- `-3`: handle allocation failure.

**Runtime lifecycle, handles, and JSON differences:**
- Bracket `verdict_*` calls on each host OS thread with balanced `verdict_rt_thread_enter()` (check `== 0`) and `verdict_rt_thread_leave()` pairs on the **same OS thread**. Both repeated `enter`/`call`/`leave` cycles and balanced nested `enter`/`leave` pairs on the same OS thread are supported; do not migrate tasks across OS threads between `enter` and `leave`. In multi-threaded or task-migrating runtimes, either pin each synchronous call (including its `enter`/`leave` pair and trap check) to one OS thread, or dedicate worker OS thread(s) that enter once on startup and leave once on shutdown.
- Native `cdylib` exports return `0` on a runtime trap; immediately check `verdict_rt_last_trap_code()` on the **same OS thread** before calling `verdict_rt_thread_leave()` (`0` = no trap), and read `verdict_rt_last_trap_msg()` (if non-null) for diagnostics.
- Session handles are cross-thread shared handles with exclusive access; callers must serialize concurrent calls targeting the same handle.
- C ABI requests accept the same JSON objects as `--compile-stdio` without requiring `id`, `op`, or `sessionId`. Responses use the same JSON format without `compileMicros` or a trailing newline, and `id` defaults to `""` when omitted.
- `verdict_session_load` accepts the optional frontend-mode fields (`hostMode`, `ignoreDatabaseDirectives`, `synthesizeUndeclaredFacts`) with the same validation semantics as `--compile-stdio` `load`, and `verdict_session_describe` returns the matching `describe` envelope (including `tables: []`, logical signatures, `contextPredicates`, and existing `dialect` resolution when the session was loaded in `"managed"` or `"test"` mode).

See [`BINDING_GUIDE.md`](BINDING_GUIDE.md) for full host-language integration details and a Python `ctypes` example.

### 2.4 WebAssembly ABI (`wasm32`)

The compiler also builds as a standalone, zero-import WebAssembly module:

```sh
blood build verdict.cabi --release --opt z --target wasm32-unknown-unknown --emit cdylib -o bin/verdict.wasm
```

- **Target features:** `simd128` is enabled by default. Build with `BLOOD_CPU=-mno-simd128` for runtimes without WebAssembly SIMD128 support.
- **Imports and memory:** The module has zero imports (`WebAssembly.Module.imports(module)` is empty) and exports linear `memory`.
- **Exported functions:**
  - `__wasm_call_ctors() -> void` — call once after instantiation before any other export.
  - `blood_alloc(size: i32, align: i32) -> i32` — allocate `size` bytes with `16`-byte alignment; treat the returned `i32` as unsigned (`>>> 0`). Returns `0` on allocation failure.
  - `blood_free(ptr: i32, size: i32) -> void` — free a buffer allocated by `blood_alloc`.
  - `__blood_last_trap_ptr() -> i32` — runtime internal.
  - `verdict_protocol_version() -> i32` — returns the protocol version (`1`).
  - `verdict_session_load(req_json_ptr: i32, req_json_len: i32, out_handle_ptr: i32, out_buf_ptr: i32, out_buf_len: i32, out_len_ptr: i32) -> i32`
  - `verdict_decode_proof(req_json_ptr: i32, req_json_len: i32, out_buf_ptr: i32, out_buf_len: i32, out_len_ptr: i32) -> i32`
  - `verdict_session_compile(handle: i64, req_json_ptr: i32, req_json_len: i32, out_buf_ptr: i32, out_buf_len: i32, out_len_ptr: i32) -> i32`
  - `verdict_session_describe(handle: i64, out_buf_ptr: i32, out_buf_len: i32, out_len_ptr: i32) -> i32`
  - `verdict_session_free(handle: i64) -> i32`
- **Runtime exports and threading:** Passing `--rt-prefix` does not rename these `wasm32` exports. The module is single-threaded and requires no thread registration (`thread_enter` / `thread_leave` are not exported).
- **Marshaling, status codes, and JSON format:** Status codes (`0`, `1`, `-1`, `-2`, `-3`), buffer-retry semantics, and JSON request/response payloads match the C shared library ABI (Section 2.3). Session handles cross the JavaScript boundary as `BigInt` (`i64`), `out_handle` and `out_len` are 8-byte little-endian `u64` slots in linear memory, and callers must recreate typed-array or `DataView` views after any call that may grow `memory.buffer`.

See [`BINDING_GUIDE.md`](BINDING_GUIDE.md) for host-memory conventions, release packaging (`verdict-blood-<tag>-wasm32.tar.gz`), and a runnable JavaScript example.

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
- **Value-independent caching:** Reusing a loaded `sessionId` across sequential `requests[]` with different actors, resources, `$globals`, or `@context` facts must never leak stale values or mis-bind parameter slots. The template cache key includes non-`"dynamic"` `contextModes` entries and, for every `@context` predicate referenced by a `@data_invariant` assumption, its mode or observed cardinality bucket (`"0"`, `"1"`, `"many"`, `"present"`, or `"absent"`).

### 3.4 PostgreSQL lowering invariants
- **Native physical columns on homogeneous schemas:** Columns mapped as `uuid`, `integer`, `bigint`, `boolean`, `text`/`varchar`, `timestamptz`, `timestamptz:s`, and `timestamptz:ms` must compare and join natively (`$N::uuid`, bare indexed columns, native `WITH RECURSIVE` working columns) with zero `to_jsonb(...)` boxing and zero `::text` casts blocking B-tree indexes.
- **Safe heterogeneous fallback:** When one logical slot legitimately combines mixed physical types (e.g., `uuid` and `text` tables for the same predicate) or polymorphic untyped variables, lowering must remain lossless without PostgreSQL type errors or cross-type coercion.
- **Non-UUID input safety:** Passing a non-UUID identity ID (e.g., `Document:missing`) against a strictly `uuid`-typed column must evaluate safely as non-matching / empty (`staticResult` or false branch) instead of raising PostgreSQL `invalid input syntax for type uuid`.
- **Deterministic text collation:** Native `text`/`varchar` equality and ordering must enforce `COLLATE "C"` semantics.
- **Native array binds:** Prefer `$N::type[]` with `unnest(...)` over per-element expanded `VALUES` lists for `@context` facts and `filter` candidates to keep SQL shape constant and bind counts within budget.
- **Dynamic identity ordering guard:** Reject `<`, `<=`, `>`, `>=` comparisons when operands resolve to identities.

### 3.5 SQLite lowering invariants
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
| **Optimization fences** | `OFFSET 0` (PG) / `LIMIT -1` (SQLite) outside recursive CTEs and `sql.isAuthorized` semi-joins | `0` | Gate |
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

## Appendix (Non-Normative): Known Database Traps

These recurring database quirks are listed as hazards to watch for, not prescribed fixes:

1. **PostgreSQL `uuid` casts fail at parse/execution time:** Binding `"missing"` to `$1::uuid` raises SQLSTATE `22P02` (`invalid input syntax for type uuid`) even inside an unreachable `AND` branch if PostgreSQL folds the parameter cast first.
2. **PostgreSQL `WITH RECURSIVE` restrictions:** A recursive CTE's recursive term may reference the working table at most once and cannot place it on the nullable side of an outer join or inside a subquery in certain positions (non-linear recursion needs care).
3. **PostgreSQL `SELECT DISTINCT` & `UNION` type resolution:** All branches of a `UNION` must resolve compatible column types; mixing `uuid` and `text` in one union without an explicit common representation fails at prepare time.
4. **JavaScript `Number` precision vs. `int64`:** Values outside `±(2^53 - 1)` corrupt if decoded as JS floats; always transmit `int64` as decimal strings over JSON.
5. **SQLite dynamic typing & `UNION` limits:** SQLite compares `1 = '1'` differently depending on column affinity and enforces `SQLITE_MAX_COMPOUND_SELECT` (default 500) on chained `UNION`s.
