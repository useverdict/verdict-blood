# Verdict Blood Binding Author Guide

This guide explains how to embed the Verdict Blood compiler into host languages such as Julia, Python, Ruby, Go, Rust, C/C++, or JavaScript/TypeScript by linking against the native C shared library (`libverdict.so` / `libverdict.dylib`), instantiating the standalone WebAssembly module (`verdict.wasm`), or spawning the NDJSON stdio binary (`bin/verdict-stdio`). Bindings can download a prebuilt `v0.x` pre-alpha release tarball from GitHub Releases (verified with `SHA256SUMS.txt`) or build from source.

The compiler is pure: it parses `.vd` policies, validates them, caches compiled templates per session, and emits parameterized PostgreSQL or SQLite SQL. Your host binding owns database connections, parameter binding, query execution, and row decoding.

## 1. Choosing an Integration Surface

Blood applications can use the pure root package directly. Run
`blood pkg add github:useverdict/verdict-blood@vX.Y.Z` with a workspace release
tag. The library works with `caps: []` and needs no FFI permission.
For other hosts, build `verdict.cabi` from `cabi/` for C or Wasm, or
`verdict.stdio.main` from `stdio/` for stdio.

| Surface | Artifact | Transport | Best for |
| --- | --- | --- | --- |
| **C shared library (`cdylib`)** | `bin/libverdict.so` (Linux) or `bin/libverdict.dylib` (macOS) + `bin/verdict.h` | In-process C ABI (`@ccall`, `ctypes`, `cgo`, `libloading`) | Native SDKs, low-latency per-request compilation, zero subprocess management |
| **WebAssembly module (`wasm32`)** | `bin/verdict.wasm` | In-process zero-import WebAssembly ABI | JavaScript/TypeScript runtimes, browsers, and sandboxed hosts without native FFI |
| **NDJSON stdio binary** | `bin/verdict-stdio --compile-stdio` | Line-delimited JSON over stdin/stdout pipes | Process-isolated workers, scripting languages without C FFI, or quick prototypes |

Both surfaces share the same compiler core, template cache, and JSON schemas (see [`SPEC.md`](SPEC.md)).

## 2. Building the Shared Library and Header

Prerequisites: [Blood](https://blood-lang.org) `0.0.26` with Clang 16+ (`clang`, `lld`).

```sh
# Linux
blood build verdict.cabi --dev --emit cdylib --emit-header bin/verdict.h --rt-prefix verdict_rt -o bin/libverdict.so

# macOS
blood build verdict.cabi --dev --emit cdylib --emit-header bin/verdict.h --rt-prefix verdict_rt -o bin/libverdict.dylib
```

- `--emit cdylib` builds a self-contained shared library with hidden runtime symbols.
- `--emit-header bin/verdict.h` generates the exact C11 header for all `@export` functions and runtime lifecycle helpers.
- `--rt-prefix verdict_rt` namespaces Blood runtime hooks as `verdict_rt_*` so they do not collide with other Blood libraries loaded in the same process.

To build the standalone NDJSON stdio binary instead:

```sh
blood build verdict.stdio.main --dev -o bin/verdict-stdio
```

### Prebuilt Release Tarballs (v0.x Pre-Alpha)

Pre-alpha `v0.x` tags are published on [GitHub Releases](https://github.com/useverdict/verdict-blood/releases) as prereleases alongside a `SHA256SUMS.txt` manifest. Supported targets:

| Target | Artifact path inside archive |
| --- | --- |
| `linux-x86_64` | `verdict-blood-<tag>-linux-x86_64/lib/libverdict.so` |
| `linux-aarch64` | `verdict-blood-<tag>-linux-aarch64/lib/libverdict.so` |
| `macos-arm64` | `verdict-blood-<tag>-macos-arm64/lib/libverdict.dylib` |
| `wasm32` | `verdict-blood-<tag>-wasm32/verdict.wasm` |

Each native `verdict-blood-<tag>-<target>.tar.gz` extracts to a single versioned directory (`verdict-blood-<tag>-<target>/`) containing:

- **Stdio binary:** `bin/verdict-stdio`
- **C shared library:** `lib/libverdict.so` (Linux) or `lib/libverdict.dylib` (macOS), built with `--release --emit cdylib --rt-prefix verdict_rt`
- **C header:** `include/verdict.h`
- **Legal notices:** `LICENSE` and `NOTICE`

The WebAssembly archive `verdict-blood-<tag>-wasm32.tar.gz` extracts to `verdict-blood-<tag>-wasm32/` containing `verdict.wasm`, `LICENSE`, and `NOTICE`.

Pre-alpha `v0.x` releases are experimental, not intended for production use, and may change incompatibly between tags. Always pin an exact release tag and target archive in SDK builds and package manifests rather than pointing at an unpinned `latest` URL.

#### Pinned Download and Verification

Replace `TAG` and `TARGET` with a published release tag (for example, `v0.1.0`) and target from the table above:

```sh
TAG="v0.x.y"
TARGET="linux-x86_64"
NAME="verdict-blood-${TAG}-${TARGET}"
ARCHIVE="${NAME}.tar.gz"
BASE="https://github.com/useverdict/verdict-blood/releases/download/${TAG}"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

curl -fsSL "${BASE}/SHA256SUMS.txt" -o "${tmp}/SHA256SUMS.txt"
curl -fsSL "${BASE}/${ARCHIVE}" -o "${tmp}/${ARCHIVE}"

(
  cd "$tmp"
  awk -v f="$ARCHIVE" '$2 == f || $2 == "*" f' SHA256SUMS.txt > archive.sha256
  test -s archive.sha256
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum -c archive.sha256
  else
    shasum -a 256 -c archive.sha256
  fi
)

mkdir -p ./verdict-dist
tar -xzf "${tmp}/${ARCHIVE}" -C ./verdict-dist
# Installed files are under ./verdict-dist/${NAME}/{bin,lib,include}/
```

After loading the shared library, call `verdict_protocol_version()` and confirm it matches `1`.

### Source Checkout vs. Distribution Layouts

- **Source checkout:** In a checkout of this repository, `bin/` (gitignored) is the conventional local build directory for `bin/libverdict.so` (Linux), `bin/libverdict.dylib` (macOS), `bin/verdict.h`, and `bin/verdict-stdio`.
- **Standard installation / distribution layout:** Release tarballs place the stdio binary at `bin/verdict-stdio`, the shared library at `lib/libverdict.so` (Linux) or `lib/libverdict.dylib` (macOS), and the C header at `include/verdict.h` inside the top-level `verdict-blood-<tag>-<target>/` directory. Do not hardcode a relative `bin/` path in a published SDK—ship platform-specific libraries via your ecosystem's native artifact mechanism (for example, Julia `Artifacts.toml` / JLL packages, Python wheel `package_data`, Ruby native extensions, or standard `lib/`/`include/` prefixes) and expose a configurable override (such as `VERDICT_LIB_PATH` or an explicit library path option) so developers can test against a local source build.

## 3. C ABI Reference

Always check the generated `bin/verdict.h` for the authoritative C declarations.

### 3.1 Exported Functions

Blood slices (`[u8]` / `mut [u8]`) lower to `(pointer, size_t)` pairs, and scalar out-parameters (`mut u64`) lower to non-null pointers:

```c
extern uint32_t verdict_protocol_version(void);

extern int32_t verdict_session_load(
    const uint8_t *req_json_ptr, size_t req_json_len,
    uint64_t *out_handle,
    uint8_t *out_buf_ptr, size_t out_buf_len,
    uint64_t *out_len
);

extern int32_t verdict_session_compile(
    uint64_t handle,
    const uint8_t *req_json_ptr, size_t req_json_len,
    uint8_t *out_buf_ptr, size_t out_buf_len,
    uint64_t *out_len
);

extern int32_t verdict_decode_proof(
    const uint8_t *req_json_ptr, size_t req_json_len,
    uint8_t *out_buf_ptr, size_t out_buf_len,
    uint64_t *out_len
);

extern int32_t verdict_session_describe(
    uint64_t handle,
    uint8_t *out_buf_ptr, size_t out_buf_len,
    uint64_t *out_len
);

extern int32_t verdict_session_free(uint64_t handle);

/* Embedding runtime lifecycle and trap helpers */
extern int32_t verdict_rt_thread_enter(void);
extern void verdict_rt_thread_leave(void);
extern int32_t verdict_rt_last_trap_code(void);
extern const char *verdict_rt_last_trap_msg(void);
extern int32_t verdict_rt_cdylib_last_trap(void);
```

- Call `verdict_protocol_version()` on startup and verify it matches `1`.
- Passing `(NULL, 0)` for an empty slice is valid; passing `(NULL, n)` with `n > 0`, or passing `NULL` for `out_handle` or `out_len`, triggers a Blood runtime trap.
- No heap pointers cross the FFI boundary: the caller allocates `out_buf`, so there is no cross-allocator `free`.

### 3.2 Status Codes and Buffer-Retry Pattern

Each session function and the proof decoder returns an `int32_t` status code:

| Status | Meaning | `out_buf` / `out_len` behavior |
| --- | --- | --- |
| `0` | Success | JSON response written to `out_buf[0..*out_len]` (UTF-8, no trailing newline or NUL terminator). |
| `1` | Output buffer too small | `*out_len` is set to the required byte count (for either a success or error JSON payload). Reallocate `out_buf` to at least `*out_len` bytes and retry. On `verdict_session_load`, `*out_handle` is set to `0` and no handle is allocated or leaked when `1` is returned. |
| `-1` | Invalid handle | Handle is unknown, already freed, or currently held by another thread. |
| `-2` | Invalid request or compiler error | JSON error object (`{"id":...,"ok":false,"error":{"code":"...","message":"..."}}`, with `"id":null` for an unreadable request and the request `"id"` for invalid proof rows or compiler errors) is written to `out_buf[0..*out_len]` (or status `1` is returned if `out_buf` is too small). |
| `-3` | Handle allocation failure | The runtime could not allocate a session handle. |

A standard call loop starts with a modest stack or heap buffer (for example, 4 KiB) and resizes once if the call returns `1`:

1. Call the function with `(buf, buf_len, &out_len)`.
2. Immediately check `verdict_rt_last_trap_code()` on the same OS thread; if non-zero, read `verdict_rt_last_trap_msg()` (if non-null) and abort or raise a fatal FFI error.
3. If the status is `1`, grow `buf` to `out_len` bytes and call again.
4. If the status is `< 0`, decode `buf[0..out_len]` as UTF-8 JSON (if `out_len > 0`) for the structured error message.

### 3.3 Thread Safety Patterns, Trap Diagnostics, and Handle Concurrency

- **Balanced `enter`/`leave` on the same OS thread:** `verdict_rt_thread_enter()`, `verdict_rt_thread_leave()`, and the trap state are OS-thread-local. Always check `verdict_rt_thread_enter() == 0` before calling `verdict_*` functions, and pair every `enter` with a matching `verdict_rt_thread_leave()` in a `finally`/`defer` block on the **same OS thread**. Both repeated `enter`/`call`/`leave` cycles and balanced nested `enter`/`leave` pairs on the same OS thread are supported (covered in `harness/ffi_smoke.c`), so helper wrappers can safely bracket individual synchronous calls even inside an outer entered scope. Do not yield or migrate tasks across OS threads between `enter` and `leave`.
- **Patterns for multi-threaded and task-migrating runtimes:** In languages with M:N task schedulers (multi-threaded Julia, Go goroutines, Ruby fibers, Rust async executors), a coroutine can resume on a different OS thread after an I/O or lock yield. Use one of two patterns:
  1. **Synchronous OS-thread bracketing:** Pin each synchronous FFI call to one OS thread (for example, `runtime.LockOSThread()` in Go, or non-yielding synchronous execution in Julia), call `verdict_rt_thread_enter()`, run the `verdict_*` call and trap check, and call `verdict_rt_thread_leave()` before unlocking or yielding.
  2. **Dedicated OS worker thread(s) (recommended for multi-threaded hosts):** Spawn one dedicated OS thread (or a fixed pool of OS threads) that calls `verdict_rt_thread_enter()` once on startup, receives `load`/`describe`/`compile`/`free` requests over a channel/queue, executes each call + trap check synchronously, and calls `verdict_rt_thread_leave()` once on shutdown. A single dedicated worker thread also serializes session handle access naturally without per-handle lock contention.
- **Trap diagnostics and pointer aliasing:** Native `cdylib` exports catch runtime traps and return `0` as a sentinel. Immediately after each `verdict_*` call—on the **same OS thread** and **before** `verdict_rt_thread_leave()`—check `verdict_rt_last_trap_code()` (`0` means no trap). When non-zero, read `verdict_rt_last_trap_msg()` (checking for `NULL` before converting to a host string) for a human-readable diagnostic; `verdict.h` also exports `verdict_rt_cdylib_last_trap()` for the thread's cdylib trap state. Common trap causes include passing `NULL` for `out_handle`/`out_len`, passing `(NULL, n > 0)` for a slice, or violating the pointer aliasing contract in `verdict.h` (mutable out-buffers and out-pointers must be exclusive and must not overlap each other or `req_json`).
- **Shared handles and serialization:** Session handles are cross-thread shared handles backed by exclusive-access storage. A handle created on one thread may be used or freed from another thread, **provided calls using the same handle are serialized** (for example, with a mutex per session object or a dedicated worker thread). Concurrent unserialized calls on the same handle fail with `-1`.
- **Cleanup:** Release every loaded handle once with `verdict_session_free(handle)`. Double-freeing returns `-1`.

### 3.4 JSON Payloads: C ABI vs. NDJSON Stdio

The C ABI accepts the same JSON request shapes documented in [`SPEC.md`](SPEC.md#21---compile-stdio-commands), with three conveniences for in-process callers:

- **Optional envelope fields:** `id`, `op`, and `sessionId` are not required in C ABI requests (the function name selects the operation and `handle` identifies the session). If `id` is omitted, it defaults to `""`.
- **No trailing newline:** Responses are raw UTF-8 JSON objects without a trailing `\n`.
- **No `compileMicros`:** C ABI responses omit `compileMicros`.

### 3.5 Policy Introspection (`describe`)

`verdict_session_describe` (and the NDJSON `describe` op) returns deterministic, sorted metadata about the loaded policy:

```json
{
  "id": "",
  "ok": true,
  "protocolVersion": 1,
  "dialect": "postgres",
  "profile": "authorization",
  "tables": [
    {
      "tableName": "memberships",
      "predicate": "membership",
      "columns": [
        { "name": "user_id", "sqlType": "uuid" },
        { "name": "doc_id", "sqlType": "uuid" },
        { "name": "role", "sqlType": "text" }
      ]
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
  "predicates": ["allow", "authorize", "membership", "token_group"],
  "entityTypes": ["Document", "Group", "User"],
  "actions": ["read"],
  "predicateSignatures": [
    { "predicate": "allow", "arity": 3, "signatures": [["User", "string", "Document"]] },
    { "predicate": "authorize", "arity": 3, "signatures": [["User", "string", "Document"]] },
    { "predicate": "membership", "arity": 3, "signatures": [["User", "Document", "string"]] },
    { "predicate": "token_group", "arity": 2, "signatures": [["User", "Group"]] }
  ],
  "authorizations": [
    { "actorType": "User", "resourceType": "Document", "actions": ["read"], "openAction": false }
  ]
}
```

All arrays (`tables`, `contextPredicates`, `globals`, `predicates`, `entityTypes`, `actions`, `predicateSignatures`, `authorizations`) are deterministically sorted and identical across the C, WebAssembly, and NDJSON stdio surfaces (aside from `compileMicros` on stdio). `predicateSignatures` lists public `(predicate, arity)` pairs with sorted argument-type tuples (`"any"` for untyped positions; `authorize` derives from `allow`). `authorizations` groups `allow` rules by `(actorType, resourceType)` with sorted `actions` and `openAction` (`true` when a rule accepts a non-literal action), and is `[]` under the `"general"` profile. Hosts can use `describe` to discover referenced tables and columns, validate runtime bindings and context predicates, drive SQLite schema introspection, or enumerate typed operations for code generation.

## 4. The Five Host-Execution Responsibilities

Because the compiler never touches a database driver, every host binding must implement five responsibilities (see [`harness/worker.mjs`](harness/worker.mjs) for a reference Node.js implementation).

### 4.1 Bind `params[]` by `kind` and `origin`

Compiled plans return `params` as an ordered array of `{ "kind": "...", "origin": { ... }, "value": ... }` objects matching `$1..$N` (PostgreSQL) or `?1..?N` (SQLite). When `templateOnly: true` is set on the compile request, each entry contains `kind` and `origin` and omits `value`.

| `kind` | JSON `value` | PostgreSQL binding | SQLite binding |
| --- | --- | --- | --- |
| `"text"` | `string` | Plain UTF-8 text | Plain UTF-8 text |
| `"uuid"` | `string` | Validated UUID string (or driver UUID) | N/A (`uuid` is PG-only) |
| `"int4"`, `"int8"` | `string` (decimal) | Signed 32/64-bit integer parsed from decimal string | Signed 64-bit integer (`Int64` / `BigInt`) — never convert through `Float64` |
| `"bool"` | `boolean` | Native boolean (`true` / `false`) | Integer `1` (`true`) or `0` (`false`) |
| `"timestamptz"` | `string` (RFC 3339 UTC) | Timestamp with time zone (set session `TIME ZONE 'UTC'`) | N/A |
| `"text[]"`, `"uuid[]"`, `"int8[]"`, `"bool[]"` | JSON array of scalars | Native PostgreSQL array bind for `unnest($N::type[])` | N/A (SQLite uses `"json"`) |
| `"json"` | `string` (JSON text) | JSON text | JSON text string for `json_each(?N)` |

Always parse `"int8"` from its decimal string directly into a signed 64-bit integer (`Int64`, `i64`, `BigInt`) to preserve full `i64` precision (`-9223372036854775808` to `9223372036854775807`).

**Driver-specific notes on arrays and JSON:**

- **PostgreSQL arrays (`text[]`, `uuid[]`, `int8[]`, `bool[]`):** PostgreSQL drivers differ in how they bind 1D array parameters for `unnest($N::type[])`. Drivers such as `node-pg` and `pgx` accept native host arrays directly, whereas `LibPQ.jl` and raw `libpq` text-mode callers expect a formatted PostgreSQL array literal string (`{...}`, with `"` and `\` escaped inside double-quoted elements) or explicit driver type handling, and Go `lib/pq` requires `pq.Array(...)`. Always verify empty arrays (`[]` -> `{}`) and strings containing quotes, backslashes, commas, braces, or whitespace against your driver.
- **SQLite `"json"` parameters:** When the compiler emits `"kind": "json"` for SQLite `json_each(?N)`, `value` is **already a JSON-encoded string** (for example, `'["a","b"]'`). Bind it directly as plain `TEXT`—do not double-encode it with your host's JSON serializer.

**Template-only compilation (`templateOnly`) and `params[].origin`:**

Across C, WebAssembly, and NDJSON stdio, passing `"templateOnly": true` (default `false`) on a `compile` request compiles or hits the same session template cache without concrete runtime values:

- Accepts type-only descriptors in operation inputs, including `{ "kind": "identity", "entityType": "..." }` without `id` and scalar descriptors without `value`.
- Makes `operation.action` optional in `"shared"` mode (`operation.mode == "shared"`).
- Does not require `runtimeBindings` or `contextFacts` values, and still returns `staticResult` for statically unsatisfiable operations. Pass `contextModes` (`"present"` or `"absent"` per `@context` predicate or `<predicate>/<arity>`) to warm templates with `@context`-conditioned `@data_invariant`s active (`"present"`) or with `@context` arms pruned (`"absent"`).
- Returns `params[]` entries with `kind` and `origin` (omitting `value`) so AOT generators and hosts can bind values later from `origin`:

| `origin` | Bound input |
| --- | --- |
| `{ "source": "actor" }` | `operation.actor` |
| `{ "source": "action" }` | `operation.action` (`"shared"` mode) |
| `{ "source": "resource" }` | `operation.resource` |
| `{ "source": "candidates" }` | `operation.candidates` / `candidateDomain` (PG array; SQLite JSON array string with `kind: "json"`) |
| `{ "source": "arg", "index": <u64> }` | 0-based bound argument in `operation.args` or `operation.terms` |
| `{ "source": "global", "name": "<name>" }` | `runtimeBindings["<name>"]` (without leading `$`) |
| `{ "source": "context", "predicate": "<name>", "arity": <u64>, "column": <u64> }` | 0-based `column` of `contextFacts` matching `(predicate, arity)` (PG array; SQLite JSON array string with `kind: "json"`) |

### 4.2 Short-Circuit `staticResult` (and `unsupported`)

Before touching the database, inspect the compile response:

- If `staticResult` is present, return or apply it immediately without executing SQL (`sql`, `params`, `resultKind`, `resultTypes`, and `cacheHit` are omitted). `staticResult` is a normal zero-query decision—not an error—whenever the policy statically evaluates to empty/false (for example, an ungranted action, an absent predicate, or a non-UUID input bound against a strictly `uuid`-typed column). Its shape depends on the operation:
  - `authorize`: `{"kind":"boolean","value":false}`
  - `enumerate`, `filter`, `sql.authorizedIds`: `{"kind":"values","values":[]}`
  - `query`, `auditInvariant`: `{"kind":"tuples","tuples":[]}`
  - `prove`: `{"kind":"proof","value":false,"steps":[]}`
  - **`sql.isAuthorized` nuance:** An unsatisfiable `sql.isAuthorized` policy template returns `{"sql":"FALSE","params":[],"resultKind":"predicate",...}` so it can be embedded directly in SQL. However, if a scalar parameter (such as `actor`) fails `uuid` validation against a strictly `uuid`-typed column, `compile` short-circuits with `staticResult: {"kind":"values","values":[]}` instead of `sql`. Always check `staticResult` before reading `plan.sql`—for `sql.isAuthorized`, treat `staticResult` as `FALSE` (either skip the host query or substitute `FALSE`).
- **Policy caveat:** Short-circuiting depends on the policy's column types and rules. Do not assume every invalid UUID produces `staticResult`: context facts or untyped rules may still match. Always inspect the response first.
- If `unsupported` is `true`, surface `reason` to the caller without executing SQL.

### 4.3 Decode Result Rows by `resultKind`

| `resultKind` | Operations | Row layout and decoding |
| --- | --- | --- |
| `"boolean"` | `authorize` | `authorize` emits `SELECT EXISTS (...) AS allowed` (1 row, 1 column). Return `false` when 0 rows are returned or the first column is null/falsy (`false`, `0`, `"f"`, `"false"`, `"0"`). Return `true` only when a row is returned and its first column is truthy (`true`, non-zero integer `1`, `"t"`, `"true"`, `"1"`). Never treat row presence alone as `true`. |
| `"values"` | `enumerate`, `filter`, `sql.authorizedIds` | One value per row (primitives or entity identities). Read `t0_value`, `resultColumn` (if present), `"v0"`, or column 0; determine type from `t0_tag` (when polymorphic/tagged) or `resultTypes[0]` (policy type name: entity type like `"Document"`, or primitive `"int"`, `"boolean"`, `"string"`, `"timestamptz"`). Identities are decoded from `"values"` via their entity type—the current compiler never emits `"identities"` as `resultKind`. |
| `"tuples"` | `query`, `auditInvariant` | For `query`, one column per free variable in left-to-right order (`t{i}_value`, `v{i}`, or column `i`), decoded using `t{i}_tag` or `resultTypes[i]`. For `auditInvariant`, `SELECT 1 AS v0 ... LIMIT 1` with `resultTypes: []`: `0` rows means no violations and `1` row (`[{"v0": 1}]`) means at least one violating database state. |
| `"proofEdges"` | `prove` | Collect all rows as objects with `vertex` and `premises`. Pass them to the proof decoder and return its `result`. |
| `"predicate"` | `sql.isAuthorized` | `sql` is a composable SQL boolean expression referencing `sqlContext.outerColumn` (and `outerActorColumn` when paired), not a standalone query. Embed it in your host `WHERE` clause (or `SELECT` list) with parameters numbered from `sqlContext.startParameter`. |

When reading `int` columns from SQLite or PostgreSQL, read 64-bit integers natively (without float coercion). For PostgreSQL `timestamptz`, set `SET TIME ZONE 'UTC'` on the connection and format/parse UTC timestamps at microsecond precision.

#### Decode a proof

Return `staticResult` directly when present. Otherwise execute the SQL and pass the complete row set to the decoder, including an empty array for a miss. Keep SQL NULL as JSON `null` and leave vertex strings intact. Each `premises` value can be JSON text from SQLite or an array decoded by a PostgreSQL driver; convert byte strings to UTF-8 text first and forward all premise items—including reserved empty-predicate assumption tuples `["", "<assumption-json>", ...]`—unchanged.

When the winning derivation relies on active `@data_invariant` assumptions (equality unification, self-join elision, TGD/context elision, or pruned `deny` rules on `authorize`), the decoded proof reports them:

- Grounded steps inferred via an assumption carry `"assumedBy": "<assumption.id>"`.
- The proof object includes top-level `"assumptions": [{ "id", "label"?, "rule", "rationale"? }, ...]` listing unique cited assumptions in first-use order for the winning derivation only (including empty-step `authorize` decisions with `steps: []`).
- When the winning derivation uses no assumptions, `"assumptions"` is omitted.

For example, a goal can reference a derived vertex and cite an assumption:

```json
{
  "id": "p1",
  "op": "decodeProof",
  "rows": [
    {
      "vertex": null,
      "premises": [
        "walk:[1]",
        ["", "{\"id\":\"via_edge\",\"label\":\"via_edge\",\"rule\":\"assume linked(x, y) if edge(x, y)\",\"rationale\":\"edge coverage\"}", ["linked", "int", "1", "int", "2"]],
        ["", "{\"id\":\"#assume_2\",\"rule\":\"assume not (linked(x, y) and blocked(x))\"}"]
      ]
    },
    {
      "vertex": "walk:[1]",
      "premises": "[[\"edge\",\"int\",\"1\",\"int\",\"2\"]]"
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

Use `op: "decodeProof"` and a request ID for NDJSON. The C and WebAssembly `verdict_decode_proof` exports are stateless (no session handle required) and accept the same JSON object with just `rows` (`id` and `op` are optional). The decoder returns `value: false` for zero rows and `value: true` for a matching goal, even when `steps` is empty. Deduplication retains the first occurrence of each fact (a direct fact wins over a later assumed copy, and vice versa), and tie-breaking uses UTF-16 code unit order over premise and assumption keys. See the [proof contract](SPEC.md#proof-results) for the full selection and tie-ordering rules.

In C, pass the UTF-8 request and its byte count to `verdict_decode_proof` inside the thread scope from Section 3.3. Use the same retry loop as for compilation.

```c
int32_t status = verdict_decode_proof(request, request_len, buf, capacity, &out_len);
```

Check the runtime trap code after each call. On status `1`, retry with at least `out_len` bytes. On status `-2`, read the `INVALID_JSON` error from the buffer (returned for invalid JSON, malformed rows or assumption tuples, or missing derivations). See [the C smoke test](harness/ffi_smoke.c) for a complete SQLite example.

### 4.4 Preserve `filter` Input Order and Multiplicity

For `operation.kind == "filter"`, the compiler may emit a query returning either:

1. A `candidate_index` column (0-based integer indices into `operation.candidates`), or
2. Allowed candidate values (decoded like `"values"`).

In both cases, return the matching elements from `operation.candidates` in their **original input order**, preserving duplicate candidates that appear more than once in the input slice.

### 4.5 Pass SQLite Table and Index Metadata at `load` Time

On SQLite, the compiler uses physical index metadata to emit SARGable index-seek query shapes. Supply `tables` in the `load` request with columns and declared indexes:

```json
{
  "dialect": "sqlite",
  "policyVd": "...",
  "tables": [
    {
      "tableName": "memberships",
      "columns": [
        { "name": "user_id", "sqlType": "text", "nullable": false },
        { "name": "doc_id", "sqlType": "text", "nullable": false }
      ],
      "indexes": [
        { "name": "idx_memberships_user", "columns": ["user_id", "doc_id"] }
      ]
    }
  ]
}
```

A SQLite host can discover this metadata automatically from an open database connection:

1. Run `PRAGMA table_info("<table>")` for column names, types, and `notnull` flags.
2. Run `PRAGMA index_list("<table>")` to list index names on the table.
3. For each index, run `PRAGMA index_info("<index>")` ordered by `seqno` to collect the indexed column names.

If you do not know the table list ahead of time, you can load the `.vd` policy once, call `verdict_session_describe` to read `tables[].tableName`, introspect those tables via `PRAGMA`, and reload the session with the discovered `tables` metadata.

## 5. End-to-End Example: Python (`ctypes` + `sqlite3`)

The example below uses only the Python 3 standard library (`ctypes`, `sqlite3`, and `json`) with zero third-party packages. It is run directly in CI as [`harness/ffi_smoke.py`](harness/ffi_smoke.py) alongside the minimal C reference [`harness/ffi_smoke.c`](harness/ffi_smoke.c) (which also covers multi-threaded handle sharing and nested `verdict_rt_thread_enter`/`leave` calls).

Downstream bindings should package or pin a specific release tag's platform tarball from `SHA256SUMS.txt` using their ecosystem's native mechanism (such as Python wheels, Julia `Artifacts.toml`, or Ruby native extensions) while keeping an environment override like `VERDICT_LIB_PATH` for local source builds.

```python
#!/usr/bin/env python3
"""Minimal Python 3 stdlib (ctypes + sqlite3) binding and smoke test for libverdict."""
import ctypes as C, json, os, sqlite3, sys

LIB_PATH = (
    os.environ.get("LIB_PATH")
    or os.environ.get("VERDICT_LIB_PATH")
    or os.path.join("bin", "libverdict.dylib" if sys.platform == "darwin" else "libverdict.so")
)
lib = C.CDLL(LIB_PATH)
U8P, U64P = C.POINTER(C.c_uint8), C.POINTER(C.c_uint64)
for name, args, res in [
    ("verdict_protocol_version", [], C.c_uint32),
    ("verdict_session_load", [U8P, C.c_size_t, U64P, U8P, C.c_size_t, U64P], C.c_int32),
    ("verdict_session_describe", [C.c_uint64, U8P, C.c_size_t, U64P], C.c_int32),
    ("verdict_session_compile", [C.c_uint64, U8P, C.c_size_t, U8P, C.c_size_t, U64P], C.c_int32),
    ("verdict_decode_proof", [U8P, C.c_size_t, U8P, C.c_size_t, U64P], C.c_int32),
    ("verdict_session_free", [C.c_uint64], C.c_int32),
    ("verdict_rt_thread_enter", [], C.c_int32),
    ("verdict_rt_thread_leave", [], None),
    ("verdict_rt_last_trap_code", [], C.c_int32),
    ("verdict_rt_last_trap_msg", [], C.c_char_p),
]:
    fn = getattr(lib, name)
    fn.argtypes, fn.restype = args, res

def call_raw(fn, *args):
    assert lib.verdict_rt_thread_enter() == 0
    try:
        res = fn(*args)
        if code := lib.verdict_rt_last_trap_code():
            msg = lib.verdict_rt_last_trap_msg()
            raise RuntimeError(f"Verdict trap {code}: {msg.decode() if msg else ''}")
        return res
    finally:
        lib.verdict_rt_thread_leave()

def call_json(fn, *prefix, cap=64):
    buf, out_len = (C.c_uint8 * cap)(), C.c_uint64(0)
    status = call_raw(fn, *prefix, buf, cap, C.byref(out_len))
    if status == 1:  # output buffer too small: resize to out_len and retry
        cap, buf = out_len.value, (C.c_uint8 * out_len.value)()
        status = call_raw(fn, *prefix, buf, cap, C.byref(out_len))
    payload = bytes(buf[: out_len.value]).decode("utf-8") if out_len.value else ""
    if status != 0:
        raise RuntimeError(f"verdict FFI error {status}: {payload}")
    return json.loads(payload)

def json_arg(obj):
    raw = json.dumps(obj).encode("utf-8")
    return (C.c_uint8 * len(raw)).from_buffer_copy(raw), len(raw)

def bind_params(params, start=1):
    # Python sqlite3 binds numbered ?1..?N placeholders using string keys ("1", "2", ...).
    return {
        str(start + i): (int(p["value"]) if p["kind"] in ("int4", "int8", "bool") else p["value"])
        for i, p in enumerate(params)
    }

def introspect_sqlite(db, table_names):
    quote = lambda s: '"' + s.replace('"', '""') + '"'
    tables = []
    for t in table_names:
        cols = [{"name": r[1], "sqlType": r[2].lower(), "nullable": r[3] == 0} for r in db.execute(f"PRAGMA table_info({quote(t)})")]
        idxs = [
            {"name": idx[1], "columns": ic}
            for idx in db.execute(f"PRAGMA index_list({quote(t)})")
            if (ic := [c[2] for c in db.execute(f"PRAGMA index_info({quote(idx[1])})") if c[2] is not None])
        ]
        tables.append({"tableName": t, "columns": cols, "indexes": idxs})
    return tables

def main():
    assert call_raw(lib.verdict_protocol_version) == 1
    db = sqlite3.connect(":memory:")
    db.executescript("""
        CREATE TABLE edges (src INTEGER, dst INTEGER);
        INSERT INTO edges VALUES (1,2), (2,3), (3,1);
        CREATE TABLE memberships (user_id TEXT NOT NULL, doc_id TEXT NOT NULL, role TEXT NOT NULL);
        CREATE INDEX idx_memberships_user ON memberships (user_id, doc_id);
        CREATE TABLE documents (id TEXT PRIMARY KEY, tenant_id TEXT NOT NULL, title TEXT NOT NULL);
        INSERT INTO memberships VALUES ('alice', 'doc1', 'viewer'), ('alice', 'doc2', 'editor');
        INSERT INTO documents VALUES ('doc1', 't1', 'Alpha'), ('doc2', 't1', 'Beta'), ('doc3', 't1', 'Secret');
    """)
    policy = (
        '@database("sqlite")\n@table("memberships", user_id: "text", doc_id: "text", role: "text")\n'
        'declare membership(User, Document, string);\n'
        '@table("edges", src: "integer", dst: "integer") declare edge(int,int);\n'
        'path(x,y) if edge(x,y); path(x,z) if path(x,y) and edge(y,z);\n'
        'allow(u: User, "read", d: Document) if membership(u, d, "viewer") or membership(u, d, "editor");\n'
    )
    handle = C.c_uint64(0)
    call_json(lib.verdict_session_load, *json_arg({"dialect": "sqlite", "policyVd": policy, "tables": introspect_sqlite(db, ["memberships", "edges"])}), C.byref(handle))
    try:
        meta = call_json(lib.verdict_session_describe, handle.value)
        assert [t["tableName"] for t in meta["tables"]] == ["edges", "memberships"] and meta["actions"] == ["read"]
        compile_op = lambda body: call_json(lib.verdict_session_compile, handle.value, *json_arg(body))
        actor, doc = {"kind": "identity", "entityType": "User", "id": "alice"}, lambda i: {"kind": "identity", "entityType": "Document", "id": i}

        plan = compile_op({"operation": {"kind": "authorize", "actor": actor, "action": "read", "resource": doc("doc1")}})
        assert bool(plan["staticResult"]["value"]) if "staticResult" in plan else bool(db.execute(plan["sql"], bind_params(plan["params"])).fetchone()[0])

        plan = compile_op({"operation": {"kind": "enumerate", "actor": actor, "action": "read", "resourceType": "Document"}})
        assert sorted(r[0] for r in db.execute(plan["sql"], bind_params(plan["params"]))) == ["doc1", "doc2"]

        cands = [doc("doc2"), doc("doc1"), doc("doc3"), doc("doc1")]
        plan = compile_op({"operation": {"kind": "filter", "actor": actor, "action": "read", "candidates": cands}})
        cur = db.execute(plan["sql"], bind_params(plan["params"]))
        cols, rows = [d[0] for d in cur.description], cur.fetchall()
        kept = ([c["id"] for i, c in enumerate(cands) if i in {r[cols.index("candidate_index")] for r in rows}]
                if "candidate_index" in cols else [c["id"] for c in cands if c["id"] in {r[0] for r in rows}])
        assert kept == ["doc2", "doc1", "doc1"]

        plan = compile_op({"operation": {"kind": "prove", "predicate": "authorize", "terms": [actor, {"kind": "string", "value": "read"}, doc("doc1")]}})
        def decode_proof(plan):
            assert plan["resultKind"] == "proofEdges"
            rows = [{"vertex": v, "premises": p} for v, p in db.execute(plan["sql"], bind_params(plan["params"]))]
            return call_json(lib.verdict_decode_proof, *json_arg({"rows": rows}), cap=1)["result"]

        proof = decode_proof(plan)
        assert proof["value"] and proof["steps"]
        terms = [{"kind": "int", "value": str(i)} for i in (1, 3)]
        proof = decode_proof(compile_op({"operation": {"kind": "prove", "predicate": "path", "terms": terms}}))
        assert proof["value"] and [s["predicate"] for s in proof["steps"]] == ["edge", "path", "edge", "path"]
        assert proof["steps"][-1]["terms"] == terms
        buf, size = (C.c_uint8 * 256)(), C.c_uint64()
        for raw in (b"{", b'{"rows":[{"vertex":null,"premises":false}]}'):
            args = ((C.c_uint8 * len(raw)).from_buffer_copy(raw), len(raw))
            assert call_raw(lib.verdict_decode_proof, *args, buf, 1, C.byref(size)) == 1
            assert 1 < size.value <= len(buf)
            assert call_raw(lib.verdict_decode_proof, *args, buf, size.value, C.byref(size)) == -2
            assert json.loads(bytes(buf[:size.value]))["error"]["code"] == "INVALID_JSON"

        plan = compile_op({"operation": {"kind": "sql.isAuthorized", "actor": actor, "action": "read", "correlated": True},
                           "sqlContext": {"startParameter": 2, "outerColumn": "d.id", "outerPhysicalType": "text"}})
        titles = [r[0] for r in db.execute(f"SELECT d.title FROM documents d WHERE d.tenant_id = ?1 AND ({plan['sql']}) ORDER BY d.id", {"1": "t1", **bind_params(plan["params"], start=2)})]
        assert titles == ["Alpha", "Beta"]
    finally:
        assert call_raw(lib.verdict_session_free, handle.value) == 0
    print("Python FFI smoke test passed")

def invariant_smoke():
    db = sqlite3.connect(":memory:")
    db.executescript("CREATE TABLE edges(src INTEGER, dst INTEGER); INSERT INTO edges VALUES (1,2);")
    policy = (
        '@table("edges", src: "integer", dst: "integer") declare edge(int,int); '
        'declare linked(int,int); @data_invariant("edge coverage") via_edge: assume linked(x,y) if edge(x,y); '
        'connected(x,y) if edge(x,y) and linked(x,y);'
    )
    handle = C.c_uint64(0)
    call_json(lib.verdict_session_load, *json_arg({"dialect": "sqlite", "policyVd": policy}), C.byref(handle))
    try:
        meta = call_json(lib.verdict_session_describe, handle.value)
        terms = [{"kind": "int", "value": str(i)} for i in (1, 2)]
        op = {"kind": "prove", "predicate": "connected", "terms": terms}
        plan = call_json(lib.verdict_session_compile, handle.value, *json_arg({"operation": op}))
        rows = [{"vertex": v, "premises": p} for v, p in db.execute(plan["sql"], bind_params(plan["params"]))]
    finally:
        assert call_raw(lib.verdict_session_free, handle.value) == 0
        db.close()
    proof = call_json(lib.verdict_decode_proof, *json_arg({"rows": rows}), cap=1)["result"]
    assert proof["steps"][1]["assumedBy"] == "via_edge"
    assumption = {"id": "via_edge", "label": "via_edge", "rationale": "edge coverage",
                  "rule": "assume linked(x, y) if edge(x, y)"}
    assert proof["assumptions"] == [assumption]
    assert plan["optimizations"][0]["assumption"] == assumption
    assert {k: meta["dataInvariants"][0][k] for k in assumption} == assumption

if __name__ == "__main__":
    main()
    invariant_smoke()
```

Run it against a local build (or point `LIB_PATH` / `VERDICT_LIB_PATH` at an extracted release tarball's `lib/libverdict.so` or `lib/libverdict.dylib`):

```sh
python3 harness/ffi_smoke.py
# Or run both the C and Python smoke tests together:
sh harness/ffi_smoke.sh
```

## 6. WebAssembly (`wasm32`)

The compiler builds as a standalone, zero-import WebAssembly module (`verdict.wasm`) with the same session lifecycle, status codes, and JSON payloads as the C shared library.

### 6.1 Building and Release Packaging

```sh
blood build verdict.cabi --release --opt z --target wasm32-unknown-unknown --emit cdylib -o bin/verdict.wasm
```

- **SIMD128:** WebAssembly `simd128` is enabled by default. Set `BLOOD_CPU=-mno-simd128` when building for runtimes without SIMD128 support.
- **Release archive:** Tagged releases publish `verdict-blood-<tag>-wasm32.tar.gz`, which extracts to the versioned directory `verdict-blood-<tag>-wasm32/` containing `verdict.wasm`, `LICENSE`, and `NOTICE`. Verify it against `SHA256SUMS.txt` using the same workflow as native tarballs (Section 2).
- **Single-threaded runtime:** The `wasm32` build is single-threaded and exports no thread-registration hooks (`thread_enter` / `thread_leave` are not required).
- **`--rt-prefix`:** Passing `--rt-prefix` does not rename the `wasm32` exports listed below.

### 6.2 Module Imports and Exports

The module requires **zero imports** (`WebAssembly.Module.imports(module)` is empty; instantiate with `{}`) and exports linear `memory` alongside these functions:

| Export | Signature | Notes |
| --- | --- | --- |
| `__wasm_call_ctors` | `() -> void` | Call once after instantiation before any other export. |
| `blood_alloc` | `(size: i32, align: i32) -> i32` | Pass `16` for `align`; convert the returned pointer to unsigned with `>>> 0`. Returns `0` on allocation failure. |
| `blood_free` | `(ptr: i32, size: i32) -> void` | Free a buffer previously allocated with `blood_alloc(size, 16)`. |
| `__blood_last_trap_ptr` | `() -> i32` | Runtime internal. |
| `verdict_protocol_version` | `() -> i32` | Returns `1`. |
| `verdict_session_load` | `(req_ptr: i32, req_len: i32, out_handle_ptr: i32, out_buf_ptr: i32, out_buf_len: i32, out_len_ptr: i32) -> i32` | Loads a policy session and writes the `u64` handle to `out_handle_ptr`. |
| `verdict_session_compile` | `(handle: i64, req_ptr: i32, req_len: i32, out_buf_ptr: i32, out_buf_len: i32, out_len_ptr: i32) -> i32` | Compiles one operation against `handle`. |
| `verdict_decode_proof` | `(req_ptr: i32, req_len: i32, out_buf_ptr: i32, out_buf_len: i32, out_len_ptr: i32) -> i32` | Decodes proof rows without a handle. |
| `verdict_session_describe` | `(handle: i64, out_buf_ptr: i32, out_buf_len: i32, out_len_ptr: i32) -> i32` | Returns sorted policy metadata JSON. |
| `verdict_session_free` | `(handle: i64) -> i32` | Releases `handle` (`0` on success, `-1` if unknown or already freed). |

### 6.3 Linear Memory, `BigInt`, and Buffer-Retry Rules

- **`BigInt` handles (`i64`):** `verdict_session_compile`, `verdict_session_describe`, and `verdict_session_free` take the `i64` session handle as a JavaScript `BigInt`.
- **Little-endian `u64` out-slots:** Allocate 8-byte slots for `out_handle` and `out_len` with `blood_alloc(8, 16)` and read them as little-endian unsigned 64-bit integers via `new DataView(memory.buffer).getBigUint64(ptr, true)`.
- **Recreate views after memory growth:** Any `blood_alloc` or `verdict_*` call can grow linear memory, detaching existing `Uint8Array` and `DataView` instances. Never cache a view across calls; construct a fresh view from `instance.exports.memory.buffer` immediately before each read or write.
- **Buffer-retry loop:** Status codes match Section 3.2 (`0` success, `1` output buffer too small, `-1` invalid handle, `-2` invalid request or compiler error, `-3` handle allocation failure). On status `1`, read the required byte count from `out_len`, free the current output buffer with `blood_free`, allocate a buffer of at least that size, and retry. When `verdict_session_load` returns `1`, it writes `0n` to `out_handle` and leaks no handle.

### 6.4 Runnable JavaScript Example

The snippet below mirrors [`harness/wasm_smoke.mjs`](harness/wasm_smoke.mjs) and runs with Node.js against `bin/verdict.wasm` (or `WASM_PATH`):

```js
import { readFileSync } from "node:fs";

const bytes = readFileSync(process.env.WASM_PATH ?? "bin/verdict.wasm");
const { instance } = await WebAssembly.instantiate(bytes, {});
const e = instance.exports;
e.__wasm_call_ctors();
if (e.verdict_protocol_version() !== 1) throw new Error("unexpected protocol version");

const alloc = (size) => {
  const ptr = e.blood_alloc(size, 16) >>> 0;
  if (ptr === 0) throw new Error(`blood_alloc(${size}) failed`);
  return ptr;
};
const readU64 = (ptr) => new DataView(e.memory.buffer).getBigUint64(ptr, true);
const handleSlot = alloc(8), lengthSlot = alloc(8);

function callJson(fn, prefixArgs, request) {
  const reqBytes = request == null ? null : new TextEncoder().encode(JSON.stringify(request));
  const reqPtr = reqBytes ? alloc(reqBytes.length) : 0;
  try {
    if (reqBytes) new Uint8Array(e.memory.buffer).set(reqBytes, reqPtr);
    const args = fn === e.verdict_session_load ? [...prefixArgs, reqPtr, reqBytes.length, handleSlot]
      : reqBytes ? [...prefixArgs, reqPtr, reqBytes.length] : [...prefixArgs];
    for (let cap = 256; ;) {
      const outCap = cap, outPtr = alloc(outCap);
      try {
        const status = fn(...args, outPtr, outCap, lengthSlot);
        const outLen = Number(readU64(lengthSlot));
        if (status === 1) { cap = outLen; continue; }
        const text = outLen ? new TextDecoder().decode(new Uint8Array(e.memory.buffer, outPtr, outLen)) : "";
        if (status !== 0) throw new Error(`verdict wasm error ${status}: ${text}`);
        return JSON.parse(text);
      } finally { e.blood_free(outPtr, outCap); }
    }
  } finally { if (reqPtr) e.blood_free(reqPtr, reqBytes.length); }
}

try {
  const policyVd = '@table("docs", id: "text") declare doc(Document); allow(User:a, "read", d) if doc(d);';
  callJson(e.verdict_session_load, [], { dialect: "postgres", policyVd });
  const handle = readU64(handleSlot); // BigInt
  try {
    const meta = callJson(e.verdict_session_describe, [handle], null);
    const plan = callJson(e.verdict_session_compile, [handle], {
      operation: { kind: "authorize", actor: { kind: "identity", entityType: "User", id: "a" },
        action: "read", resource: { kind: "identity", entityType: "Document", id: "d" } },
    });
    const rows = [{ vertex: null, premises: [["doc", "Document", "d"]] }];
    const { result } = callJson(e.verdict_decode_proof, [], { rows });
    console.log(result);
    console.log({ actions: meta.actions, sql: plan.sql, params: plan.params });
  } finally { e.verdict_session_free(handle); }
} finally { e.blood_free(lengthSlot, 8); e.blood_free(handleSlot, 8); }
```
