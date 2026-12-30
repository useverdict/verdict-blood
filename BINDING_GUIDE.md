# Verdict Blood Binding Author Guide

This guide explains how to embed the Verdict Blood compiler into host languages such as Julia, Python, Ruby, Go, Rust, or C/C++ by linking against the native C shared library (`libverdict.so` / `libverdict.dylib`) or spawning the NDJSON stdio binary (`bin/verdict-blood`). Bindings can download a prebuilt `v0.x` pre-alpha release tarball from GitHub Releases (verified with `SHA256SUMS.txt`) or build from source.

The compiler is pure: it parses `.vd` policies, validates them, caches compiled templates per session, and emits parameterized PostgreSQL or SQLite SQL. Your host binding owns database connections, parameter binding, query execution, and row decoding.

## 1. Choosing an Integration Surface

| Surface | Artifact | Transport | Best for |
| --- | --- | --- | --- |
| **C shared library (`cdylib`)** | `bin/libverdict.so` (Linux) or `bin/libverdict.dylib` (macOS) + `bin/verdict.h` | In-process C ABI (`@ccall`, `ctypes`, `cgo`, `libloading`) | Native SDKs, low-latency per-request compilation, zero subprocess management |
| **NDJSON stdio binary** | `bin/verdict-blood --compile-stdio` | Line-delimited JSON over stdin/stdout pipes | Process-isolated workers, scripting languages without C FFI, or quick prototypes |

Both surfaces share the same compiler core, template cache, and JSON schemas (see [`SPEC.md`](SPEC.md)).

## 2. Building the Shared Library and Header

Prerequisites: [Blood](https://blood-lang.org) `0.0.26` with Clang 16+ (`clang`, `lld`).

```sh
# Linux
blood build --dev --emit cdylib --emit-header bin/verdict.h --rt-prefix verdict_rt -o bin/libverdict.so

# macOS
blood build --dev --emit cdylib --emit-header bin/verdict.h --rt-prefix verdict_rt -o bin/libverdict.dylib
```

- `--emit cdylib` builds a self-contained shared library with hidden runtime symbols.
- `--emit-header bin/verdict.h` generates the exact C11 header for all `@export` functions and runtime lifecycle helpers.
- `--rt-prefix verdict_rt` namespaces Blood runtime hooks as `verdict_rt_*` so they do not collide with other Blood libraries loaded in the same process.

To build the standalone NDJSON CLI instead:

```sh
blood build --dev -o bin/verdict-blood
```

### Prebuilt Release Tarballs (v0.x Pre-Alpha)

Pre-alpha `v0.x` tags are published on [GitHub Releases](https://github.com/useverdict/verdict-blood/releases) as prereleases alongside a `SHA256SUMS.txt` manifest. Supported targets:

| Target | Library path inside archive |
| --- | --- |
| `linux-x86_64` | `verdict-blood-<tag>-linux-x86_64/lib/libverdict.so` |
| `linux-aarch64` | `verdict-blood-<tag>-linux-aarch64/lib/libverdict.so` |
| `macos-arm64` | `verdict-blood-<tag>-macos-arm64/lib/libverdict.dylib` |

Each `verdict-blood-<tag>-<target>.tar.gz` extracts to a single versioned directory (`verdict-blood-<tag>-<target>/`) containing:

- **CLI:** `bin/verdict-blood`
- **C shared library:** `lib/libverdict.so` (Linux) or `lib/libverdict.dylib` (macOS), built with `--release --emit cdylib --rt-prefix verdict_rt`
- **C header:** `include/verdict.h`
- **Legal notices:** `LICENSE` and `NOTICE`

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

- **Source checkout:** In a checkout of this repository, `bin/` (gitignored) is the conventional local build directory for `bin/libverdict.so` (Linux), `bin/libverdict.dylib` (macOS), `bin/verdict.h`, and `bin/verdict-blood`.
- **Standard installation / distribution layout:** Release tarballs place the CLI at `bin/verdict-blood`, the shared library at `lib/libverdict.so` (Linux) or `lib/libverdict.dylib` (macOS), and the C header at `include/verdict.h` inside the top-level `verdict-blood-<tag>-<target>/` directory. Do not hardcode a relative `bin/` path in a published SDK—ship platform-specific libraries via your ecosystem's native artifact mechanism (for example, Julia `Artifacts.toml` / JLL packages, Python wheel `package_data`, Ruby native extensions, or standard `lib/`/`include/` prefixes) and expose a configurable override (such as `VERDICT_LIB_PATH` or an explicit library path option) so developers can test against a local source build.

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

Every session function returns an `int32_t` status code:

| Status | Meaning | `out_buf` / `out_len` behavior |
| --- | --- | --- |
| `0` | Success | JSON response written to `out_buf[0..*out_len]` (UTF-8, no trailing newline or NUL terminator). |
| `1` | Output buffer too small | `*out_len` is set to the required byte count (for either a success or error JSON payload). Reallocate `out_buf` to at least `*out_len` bytes and retry. On `verdict_session_load`, `*out_handle` is set to `0` and no handle is allocated or leaked when `1` is returned. |
| `-1` | Invalid handle | Handle is unknown, already freed, or currently held by another thread. |
| `-2` | Invalid request or compiler error | JSON error object (`{"id":...,"ok":false,"error":{"code":"...","message":"..."}}`, with `"id":null` for invalid JSON and the request `"id"` for compiler errors) is written to `out_buf[0..*out_len]` (or status `1` is returned if `out_buf` is too small). |
| `-3` | Handle allocation failure | The runtime could not allocate a session handle. |

A standard call loop starts with a modest stack or heap buffer (for example, 4 KiB) and resizes once if the call returns `1`:

1. Call the `verdict_session_*` function with `(buf, buf_len, &out_len)`.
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
  "actions": ["read"]
}
```

All arrays (`tables`, `contextPredicates`, `globals`, `predicates`, `entityTypes`, `actions`) are deterministically sorted. Hosts can use `describe` to discover which tables and columns a policy references, validate runtime bindings and context predicates, or drive schema introspection on SQLite.

## 4. The Five Host-Execution Responsibilities

Because the compiler never touches a database driver, every host binding must implement five responsibilities (see [`harness/worker.mjs`](harness/worker.mjs) for a reference Node.js implementation).

### 4.1 Bind `params[]` by `kind`

Compiled plans return `params` as an ordered array of `{ "kind": "...", "value": ... }` objects matching `$1..$N` (PostgreSQL) or `?1..?N` (SQLite):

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

### 4.2 Short-Circuit `staticResult` (and `unsupported`)

Before touching the database, inspect the compile response:

- If `staticResult` is present, return or apply it immediately without executing SQL (`sql`, `params`, `resultKind`, `resultTypes`, and `cacheHit` are omitted). `staticResult` is a normal zero-query decision—not an error—whenever the policy statically evaluates to empty/false (for example, an ungranted action, an absent predicate, or a non-UUID input bound against a strictly `uuid`-typed column). Its shape depends on the operation:
  - `authorize`: `{"kind":"boolean","value":false}`
  - `enumerate`, `filter`, `sql.enumerate`: `{"kind":"values","values":[]}`
  - `query`: `{"kind":"tuples","tuples":[]}`
  - `prove`: `{"kind":"proof","value":false,"steps":[]}`
  - **`sql.exists` nuance:** An unsatisfiable `sql.exists` policy template returns `{"sql":"FALSE","params":[],"resultKind":"predicate",...}` so it can be embedded directly in SQL. However, if a scalar parameter (such as `actor`) fails `uuid` validation against a strictly `uuid`-typed column, `compile` short-circuits with `staticResult: {"kind":"values","values":[]}` instead of `sql`. Always check `staticResult` before reading `plan.sql`—for `sql.exists`, treat `staticResult` as `FALSE` (either skip the host query or substitute `FALSE`).
- **Policy caveat:** Short-circuiting depends on the policy's column types and rules. Do not assume every invalid UUID produces `staticResult`: context facts or untyped rules may still match. Always inspect the response first.
- If `unsupported` is `true`, surface `reason` to the caller without executing SQL.

### 4.3 Decode Result Rows by `resultKind`

| `resultKind` | Operations | Row layout and decoding |
| --- | --- | --- |
| `"boolean"` | `authorize` | `authorize` emits `SELECT EXISTS (...) AS allowed` (1 row, 1 column). Return `false` when 0 rows are returned or the first column is null/falsy (`false`, `0`, `"f"`, `"false"`, `"0"`). Return `true` only when a row is returned and its first column is truthy (`true`, non-zero integer `1`, `"t"`, `"true"`, `"1"`). Never treat row presence alone as `true`. |
| `"values"` | `enumerate`, `filter`, `sql.enumerate` | One value per row (primitives or entity identities). Read `t0_value`, `resultColumn` (if present), `"v0"`, or column 0; determine type from `t0_tag` (when polymorphic/tagged) or `resultTypes[0]` (policy type name: entity type like `"Document"`, or primitive `"int"`, `"boolean"`, `"string"`, `"timestamptz"`). Identities are decoded from `"values"` via their entity type—the current compiler never emits `"identities"` as `resultKind`. |
| `"tuples"` | `query` | One column per free variable in left-to-right order (`t{i}_value`, `v{i}`, or column `i`), decoded using `t{i}_tag` or `resultTypes[i]`. |
| `"proof"` | `prove` | Single row with boolean `value` and JSON array `steps`. SQLite returns `steps` as JSON text; PostgreSQL returns `json` (`COALESCE(array_to_json(steps), '[]'::json)`), which some drivers (such as `node-pg`) auto-parse while others (such as `LibPQ.jl` by default) return as a JSON string—parse strings/bytes as JSON and accept already-parsed arrays directly. |
| `"predicate"` | `sql.exists` | `sql` is a composable SQL boolean expression referencing `sqlContext.outerColumn` (and `outerActorColumn` when paired), not a standalone query. Embed it in your host `WHERE` clause (or `SELECT` list) with parameters numbered from `sqlContext.startParameter`. |

When reading `int` columns from SQLite or PostgreSQL, read 64-bit integers natively (without float coercion). For PostgreSQL `timestamptz`, set `SET TIME ZONE 'UTC'` on the connection and format/parse UTC timestamps at microsecond precision.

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
        CREATE TABLE memberships (user_id TEXT NOT NULL, doc_id TEXT NOT NULL, role TEXT NOT NULL);
        CREATE INDEX idx_memberships_user ON memberships (user_id, doc_id);
        CREATE TABLE documents (id TEXT PRIMARY KEY, tenant_id TEXT NOT NULL, title TEXT NOT NULL);
        INSERT INTO memberships VALUES ('alice', 'doc1', 'viewer'), ('alice', 'doc2', 'editor');
        INSERT INTO documents VALUES ('doc1', 't1', 'Alpha'), ('doc2', 't1', 'Beta'), ('doc3', 't1', 'Secret');
    """)
    policy = (
        '@database("sqlite")\n@table("memberships", user_id: "text", doc_id: "text", role: "text")\n'
        'declare membership(User, Document, string);\n'
        'allow(u: User, "read", d: Document) if membership(u, d, "viewer") or membership(u, d, "editor");\n'
    )
    handle = C.c_uint64(0)
    call_json(lib.verdict_session_load, *json_arg({"dialect": "sqlite", "policyVd": policy, "tables": introspect_sqlite(db, ["memberships"])}), C.byref(handle))
    try:
        meta = call_json(lib.verdict_session_describe, handle.value)
        assert [t["tableName"] for t in meta["tables"]] == ["memberships"] and meta["actions"] == ["read"]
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
        val, steps = db.execute(plan["sql"], bind_params(plan["params"])).fetchone()
        assert bool(val) and len(json.loads(steps)) > 0

        plan = compile_op({"operation": {"kind": "sql.exists", "actor": actor, "action": "read", "correlated": True},
                           "sqlContext": {"startParameter": 2, "outerColumn": "d.id", "outerPhysicalType": "text"}})
        titles = [r[0] for r in db.execute(f"SELECT d.title FROM documents d WHERE d.tenant_id = ?1 AND ({plan['sql']}) ORDER BY d.id", {"1": "t1", **bind_params(plan["params"], start=2)})]
        assert titles == ["Alpha", "Beta"]
    finally:
        assert call_raw(lib.verdict_session_free, handle.value) == 0
    print("Python FFI smoke test passed")

if __name__ == "__main__":
    main()
```

Run it against a local build (or point `LIB_PATH` / `VERDICT_LIB_PATH` at an extracted release tarball's `lib/libverdict.so` or `lib/libverdict.dylib`):

```sh
python3 harness/ffi_smoke.py
# Or run both the C and Python smoke tests together:
sh harness/ffi_smoke.sh
```
