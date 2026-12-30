# Verdict Blood Binding Author Guide

This guide explains how to embed the Verdict Blood compiler into host languages such as Julia, Python, Ruby, Go, Rust, or C/C++ by linking against the native C shared library (`libverdict.so` / `libverdict.dylib`) or spawning the NDJSON stdio binary (`bin/verdict-blood`).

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

### Source Checkout vs. Distribution Layouts

- **Source checkout:** In a checkout of this repository, `bin/` (gitignored) is the conventional local build directory for `bin/libverdict.so` (Linux), `bin/libverdict.dylib` (macOS), `bin/verdict.h`, and `bin/verdict-blood`.
- **Standard installation / distribution layout:** Installed prefixes and packaged distributions typically place the shared library at `lib/libverdict.so` (Linux) or `lib/libverdict.dylib` (macOS) and the C header at `include/verdict.h`. Do not hardcode a relative `bin/` path in a published SDK—ship platform-specific libraries via your ecosystem's native artifact mechanism (for example, Julia `Artifacts.toml` / JLL packages, Python wheel `package_data`, Ruby native extensions, or standard `lib/`/`include/` prefixes) and expose a configurable override (such as `VERDICT_LIB_PATH` or an explicit library path option) so developers can test against a local source build.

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

## 5. End-to-End Example: Julia (`@ccall` + `LibPQ.jl` / `SQLite.jl`)

The example below wraps `libverdict.so` (or `libverdict.dylib`) in a minimal Julia module using `@ccall`, loads a `.vd` policy, inspects it with `describe`, and executes `authorize`, `enumerate`, `filter`, `prove`, and `sql.exists` against PostgreSQL (`LibPQ.jl`) or SQLite (`SQLite.jl`).

### Julia Packages and Library Configuration

Install the required Julia packages (or only the database driver you use):

```julia
using Pkg
Pkg.add(["JSON3", "DBInterface", "LibPQ", "SQLite"])
```

In a published Julia package, keep `LibPQ` and `SQLite` as optional package extensions (`weakdeps`) rather than hard dependencies of the core FFI module.

The example reads the shared-library path from `ENV["VERDICT_LIB_PATH"]` and falls back to the source-checkout `bin/` directory. Because `@ccall` resolves `const LIBVERDICT` at module load time, set `VERDICT_LIB_PATH` before loading the module (or use `Artifacts.toml` / a JLL package, or `Libdl.dlopen` + `Libdl.dlsym` + `ccall` if you need to select the library path dynamically at runtime).

### Sample Policy (`policy.vd`)

```verdict
@database("postgres")

@table("memberships", user_id: "uuid", doc_id: "uuid", role: "text")
declare membership(User, Document, string);

@context
declare token_group(User, Group);

declare $now: int;

allow(u: User, "read", d: Document) if
  membership(u, d, "viewer") or
  membership(u, d, "editor");
```

### Julia Binding and Execution

Run the example in a single-threaded Julia process (default `julia` with 1 thread) so the balanced `thread_enter()` / `thread_leave()` pair brackets the same OS thread. In multi-threaded Julia (`julia -t auto`), Julia's scheduler can migrate tasks across OS threads across yield points; either bracket each synchronous, non-yielding FFI call with balanced `thread_enter()` / `thread_leave()` on the same OS thread (balanced nesting and repeated cycles on one OS thread are supported), or run a dedicated OS worker thread (reading requests from a `Channel`) that calls `thread_enter()` once on startup and `thread_leave()` once on shutdown.

```julia
module VerdictFFI

using JSON3
using LibPQ
using SQLite
using DBInterface

const LIBVERDICT = get(
    ENV,
    "VERDICT_LIB_PATH",
    joinpath(@__DIR__, "bin", Sys.isapple() ? "libverdict.dylib" : "libverdict.so"),
)

# --- Blood runtime thread lifecycle and trap inspection ---

thread_enter() = @ccall LIBVERDICT.verdict_rt_thread_enter()::Int32
thread_leave() = @ccall LIBVERDICT.verdict_rt_thread_leave()::Cvoid
last_trap_code() = @ccall LIBVERDICT.verdict_rt_last_trap_code()::Int32

function last_trap_msg()::String
    ptr = @ccall LIBVERDICT.verdict_rt_last_trap_msg()::Cstring
    return ptr == C_NULL ? "" : unsafe_string(ptr)
end

function check_no_trap(fn_name::AbstractString)
    code = last_trap_code()
    if code != 0
        msg = last_trap_msg()
        detail = isempty(msg) ? "" : " ($(msg))"
        error("Verdict runtime trap in $(fn_name): code=$(code)$(detail)")
    end
end

function protocol_version()::UInt32
    v = @ccall LIBVERDICT.verdict_protocol_version()::UInt32
    check_no_trap("verdict_protocol_version")
    return v
end

# --- Generic caller-owned buffer with status == 1 retry ---

function call_json(f::Function, fn_name::AbstractString; initial_cap::Int = 4096)::String
    buf = Vector{UInt8}(undef, initial_cap)
    out_len = Ref{UInt64}(0)

    status = f(buf, out_len)
    check_no_trap(fn_name)

    if status == 1
        resize!(buf, Int(out_len[]))
        status = f(buf, out_len)
        check_no_trap(fn_name)
    end

    n = min(Int(out_len[]), length(buf))
    payload = n > 0 ? String(buf[1:n]) : ""

    if status == 0
        return payload
    elseif status == -1
        error("$(fn_name): invalid or busy session handle")
    elseif status == -2
        error("$(fn_name): compiler/request error: $(payload)")
    elseif status == -3
        error("$(fn_name): session handle allocation failed")
    else
        error("$(fn_name): unexpected status $(status): $(payload)")
    end
end

# --- Thread-safe Session wrapper (serializes calls per handle) ---

mutable struct Session
    handle::UInt64
    lock::ReentrantLock
    closed::Bool
end

function load_session(policy_vd::AbstractString;
                      dialect::AbstractString = "postgres",
                      profile::AbstractString = "authorization",
                      tables = nothing)::Session
    req_dict = Dict{String, Any}(
        "dialect" => dialect,
        "profile" => profile,
        "policyVd" => policy_vd,
    )
    if tables !== nothing
        req_dict["tables"] = tables
    end
    req_bytes = Vector{UInt8}(codeunits(JSON3.write(req_dict)))
    out_handle = Ref{UInt64}(0)

    call_json("verdict_session_load") do buf, out_len
        @ccall LIBVERDICT.verdict_session_load(
            req_bytes::Ptr{UInt8},
            length(req_bytes)::Csize_t,
            out_handle::Ptr{UInt64},
            buf::Ptr{UInt8},
            length(buf)::Csize_t,
            out_len::Ptr{UInt64},
        )::Int32
    end

    return Session(out_handle[], ReentrantLock(), false)
end

function Base.close(s::Session)
    lock(s.lock) do
        if !s.closed
            status = @ccall LIBVERDICT.verdict_session_free(s.handle::UInt64)::Int32
            check_no_trap("verdict_session_free")
            s.closed = true
            status == 0 || error("verdict_session_free failed with status $(status)")
        end
    end
    return nothing
end

function describe(s::Session)
    raw = lock(s.lock) do
        s.closed && error("session is closed")
        call_json("verdict_session_describe") do buf, out_len
            @ccall LIBVERDICT.verdict_session_describe(
                s.handle::UInt64,
                buf::Ptr{UInt8},
                length(buf)::Csize_t,
                out_len::Ptr{UInt64},
            )::Int32
        end
    end
    return JSON3.read(raw)
end

function compile(s::Session, req_dict::AbstractDict)
    req_bytes = Vector{UInt8}(codeunits(JSON3.write(req_dict)))
    raw = lock(s.lock) do
        s.closed && error("session is closed")
        call_json("verdict_session_compile") do buf, out_len
            @ccall LIBVERDICT.verdict_session_compile(
                s.handle::UInt64,
                req_bytes::Ptr{UInt8},
                length(req_bytes)::Csize_t,
                buf::Ptr{UInt8},
                length(buf)::Csize_t,
                out_len::Ptr{UInt64},
            )::Int32
        end
    end
    return JSON3.read(raw)
end

# --- Host parameter binding and row decoding ---

function pg_text_array_literal(items)::String
    isempty(items) && return "{}"
    quoted = [
        "\"" * replace(replace(String(x), "\\" => "\\\\"), "\"" => "\\\"") * "\""
        for x in items
    ]
    return "{" * join(quoted, ",") * "}"
end

function bind_pg_param(p)
    kind = String(p.kind)
    val = p.value
    if kind == "int4"
        return parse(Int32, String(val))
    elseif kind == "int8"
        return parse(Int64, String(val))
    elseif kind == "bool"
        return Bool(val)
    elseif kind == "int8[]"
        # LibPQ.jl sends text-format parameters; format 1D arrays as PostgreSQL array literals.
        return "{" * join([string(parse(Int64, String(x))) for x in val], ",") * "}"
    elseif kind == "bool[]"
        return "{" * join([Bool(x) ? "true" : "false" for x in val], ",") * "}"
    elseif kind == "text[]" || kind == "uuid[]"
        return pg_text_array_literal(val)
    else # "text", "uuid", "timestamptz", "json"
        return String(val)
    end
end

function bind_sqlite_param(p)
    kind = String(p.kind)
    val = p.value
    if kind == "int4" || kind == "int8"
        return parse(Int64, String(val))
    elseif kind == "bool"
        return Bool(val) ? Int64(1) : Int64(0)
    else # "text", "json"
        return String(val)
    end
end

function decode_boolean_row(rows)::Bool
    isempty(rows) && return false
    v = first(values(first(rows)))
    v === missing && return false
    v isa Bool && return v
    v isa Integer && return v != 0
    return lowercase(strip(String(v))) in ("t", "true", "1")
end

function decode_value_row(row, result_types, result_column = nothing)
    val = if hasproperty(row, :t0_value)
        getproperty(row, :t0_value)
    elseif result_column !== nothing && hasproperty(row, Symbol(result_column))
        getproperty(row, Symbol(result_column))
    elseif hasproperty(row, :v0)
        getproperty(row, :v0)
    else
        first(values(row))
    end
    tag = hasproperty(row, :t0_tag) ? getproperty(row, :t0_tag) : nothing
    typ = (tag !== nothing && tag !== missing) ? String(tag) : String(result_types[1])

    if typ == "int" || typ == "integer" || typ == "bigint"
        return Dict("kind" => "int", "value" => string(val))
    elseif typ == "boolean" || typ == "bool"
        b = val isa Bool ? val : val isa Integer ? (val != 0) : lowercase(strip(String(val))) in ("t", "true", "1")
        return Dict("kind" => "bool", "value" => b)
    elseif typ == "string" || typ == "text"
        return Dict("kind" => "string", "value" => String(val))
    elseif typ == "timestamptz"
        return Dict("kind" => "timestamptz", "iso" => String(val))
    else
        return Dict("kind" => "identity", "entityType" => typ, "id" => String(val))
    end
end

function decode_proof_row(rows)
    isempty(rows) && error("missing proof result row")
    row = first(rows)
    raw_val = row.value
    allowed = raw_val isa Bool ? raw_val : raw_val isa Integer ? (raw_val != 0) : lowercase(strip(String(raw_val))) in ("t", "true", "1")
    raw_steps = row.steps
    # SQLite returns TEXT; LibPQ.jl returns JSON as String by default; other drivers may pre-parse JSON.
    steps = (raw_steps isa AbstractString || raw_steps isa AbstractVector{UInt8}) ? JSON3.read(raw_steps) : raw_steps
    return (value = allowed, steps = steps)
end

function authorize_pg(s::Session, conn::LibPQ.Connection;
                      actor_type::AbstractString, actor_id::AbstractString,
                      action::AbstractString,
                      resource_type::AbstractString, resource_id::AbstractString,
                      runtime_bindings = Dict{String, Any}(),
                      context_facts = Any[])::Bool
    plan = compile(s, Dict(
        "runtimeBindings" => runtime_bindings,
        "contextFacts" => context_facts,
        "operation" => Dict(
            "id" => "authz",
            "kind" => "authorize",
            "actor" => Dict("kind" => "identity", "entityType" => actor_type, "id" => actor_id),
            "action" => action,
            "resource" => Dict("kind" => "identity", "entityType" => resource_type, "id" => resource_id),
        ),
    ))
    haskey(plan, :staticResult) && return Bool(plan.staticResult.value)
    haskey(plan, :unsupported) && error("unsupported operation: $(plan.reason)")

    params = [bind_pg_param(p) for p in get(plan, :params, Any[])]
    result = LibPQ.execute(conn, String(plan.sql), params)
    try
        rows = collect(result)
        return decode_boolean_row(rows)
    finally
        close(result)
    end
end

function enumerate_pg(s::Session, conn::LibPQ.Connection;
                      actor_type::AbstractString, actor_id::AbstractString,
                      action::AbstractString,
                      resource_type::AbstractString,
                      runtime_bindings = Dict{String, Any}(),
                      context_facts = Any[])
    plan = compile(s, Dict(
        "runtimeBindings" => runtime_bindings,
        "contextFacts" => context_facts,
        "operation" => Dict(
            "id" => "enum",
            "kind" => "enumerate",
            "actor" => Dict("kind" => "identity", "entityType" => actor_type, "id" => actor_id),
            "action" => action,
            # Policy type name: entity type (e.g. "Document") or "int" / "boolean" / "string" / "timestamptz"
            "resourceType" => resource_type,
        ),
    ))
    haskey(plan, :staticResult) && return Dict{String, Any}[]
    haskey(plan, :unsupported) && error("unsupported operation: $(plan.reason)")

    params = [bind_pg_param(p) for p in get(plan, :params, Any[])]
    result = LibPQ.execute(conn, String(plan.sql), params)
    try
        col = haskey(plan, :resultColumn) ? String(plan.resultColumn) : nothing
        return [decode_value_row(r, plan.resultTypes, col) for r in result]
    finally
        close(result)
    end
end

function filter_pg(s::Session, conn::LibPQ.Connection;
                   actor_type::AbstractString, actor_id::AbstractString,
                   action::AbstractString,
                   candidates::AbstractVector,
                   runtime_bindings = Dict{String, Any}(),
                   context_facts = Any[])
    plan = compile(s, Dict(
        "runtimeBindings" => runtime_bindings,
        "contextFacts" => context_facts,
        "operation" => Dict(
            "id" => "filter",
            "kind" => "filter",
            "actor" => Dict("kind" => "identity", "entityType" => actor_type, "id" => actor_id),
            "action" => action,
            "candidates" => candidates,
        ),
    ))
    haskey(plan, :staticResult) && return eltype(candidates)[]
    haskey(plan, :unsupported) && error("unsupported operation: $(plan.reason)")

    params = [bind_pg_param(p) for p in get(plan, :params, Any[])]
    result = LibPQ.execute(conn, String(plan.sql), params)
    try
        rows = collect(result)
        isempty(rows) && return eltype(candidates)[]
        if hasproperty(first(rows), :candidate_index)
            selected = Set(Int(r.candidate_index) for r in rows)
            return [c for (i, c) in enumerate(candidates) if (i - 1) in selected]
        end
        col = haskey(plan, :resultColumn) ? String(plan.resultColumn) : nothing
        allowed = Set(JSON3.write(decode_value_row(r, plan.resultTypes, col)) for r in rows)
        return [c for c in candidates if JSON3.write(c) in allowed]
    finally
        close(result)
    end
end

function prove_pg(s::Session, conn::LibPQ.Connection;
                  predicate::AbstractString,
                  terms::AbstractVector,
                  runtime_bindings = Dict{String, Any}(),
                  context_facts = Any[])
    plan = compile(s, Dict(
        "runtimeBindings" => runtime_bindings,
        "contextFacts" => context_facts,
        "operation" => Dict(
            "id" => "prove",
            "kind" => "prove",
            "predicate" => predicate,
            "terms" => terms,
        ),
    ))
    haskey(plan, :staticResult) && return (value = Bool(plan.staticResult.value), steps = plan.staticResult.steps)
    haskey(plan, :unsupported) && error("unsupported operation: $(plan.reason)")

    params = [bind_pg_param(p) for p in get(plan, :params, Any[])]
    result = LibPQ.execute(conn, String(plan.sql), params)
    try
        return decode_proof_row(collect(result))
    finally
        close(result)
    end
end

function list_readable_docs_pg(s::Session, conn::LibPQ.Connection;
                               tenant_id::AbstractString,
                               actor_type::AbstractString, actor_id::AbstractString,
                               action::AbstractString,
                               runtime_bindings = Dict{String, Any}(),
                               context_facts = Any[])
    # Host query binds $1 (tenant_id), so Verdict parameters start at $2.
    plan = compile(s, Dict(
        "runtimeBindings" => runtime_bindings,
        "contextFacts" => context_facts,
        "operation" => Dict(
            "id" => "docs_exists",
            "kind" => "sql.exists",
            "actor" => Dict("kind" => "identity", "entityType" => actor_type, "id" => actor_id),
            "action" => action,
            "correlated" => true, # JSON boolean: true -> correlated EXISTS (...); false -> semi-join
        ),
        "sqlContext" => Dict(
            "startParameter" => 2,
            "outerColumn" => "d.id",
            "outerPhysicalType" => "uuid",
        ),
    ))
    # Invalid UUID actor against a strictly uuid column short-circuits to staticResult.
    haskey(plan, :staticResult) && return NamedTuple[]
    haskey(plan, :unsupported) && error("unsupported operation: $(plan.reason)")

    sql = "SELECT d.id, d.title FROM documents d WHERE d.tenant_id = \$1 AND ($(plan.sql))"
    params = Any[String(tenant_id); [bind_pg_param(p) for p in get(plan, :params, Any[])]]
    result = LibPQ.execute(conn, sql, params)
    try
        return collect(result)
    finally
        close(result)
    end
end

function introspect_sqlite_tables(db::SQLite.DB, table_names::Vector{String})
    out = Vector{Dict{String, Any}}()
    for t in table_names
        quoted = "\"" * replace(t, "\"" => "\"\"") * "\""
        cols = [
            Dict(
                "name" => String(r.name),
                "sqlType" => lowercase(String(r.type)),
                "nullable" => (r.notnull == 0),
            )
            for r in DBInterface.execute(db, "PRAGMA table_info($(quoted))")
        ]
        indexes = Vector{Dict{String, Any}}()
        for idx in DBInterface.execute(db, "PRAGMA index_list($(quoted))")
            idx_name = String(idx.name)
            idx_q = "\"" * replace(idx_name, "\"" => "\"\"") * "\""
            idx_cols = [
                String(c.name)
                for c in DBInterface.execute(db, "PRAGMA index_info($(idx_q))")
                if c.name !== missing
            ]
            !isempty(idx_cols) && push!(indexes, Dict("name" => idx_name, "columns" => idx_cols))
        end
        push!(out, Dict("tableName" => t, "columns" => cols, "indexes" => indexes))
    end
    return out
end

function authorize_sqlite(s::Session, db::SQLite.DB;
                          actor_type::AbstractString, actor_id::AbstractString,
                          action::AbstractString,
                          resource_type::AbstractString, resource_id::AbstractString,
                          runtime_bindings = Dict{String, Any}(),
                          context_facts = Any[])::Bool
    plan = compile(s, Dict(
        "runtimeBindings" => runtime_bindings,
        "contextFacts" => context_facts,
        "operation" => Dict(
            "id" => "authz",
            "kind" => "authorize",
            "actor" => Dict("kind" => "identity", "entityType" => actor_type, "id" => actor_id),
            "action" => action,
            "resource" => Dict("kind" => "identity", "entityType" => resource_type, "id" => resource_id),
        ),
    ))
    haskey(plan, :staticResult) && return Bool(plan.staticResult.value)
    haskey(plan, :unsupported) && error("unsupported operation: $(plan.reason)")

    params = [bind_sqlite_param(p) for p in get(plan, :params, Any[])]
    rows = collect(DBInterface.execute(db, String(plan.sql), params))
    return decode_boolean_row(rows)
end

end # module VerdictFFI

# --- Example usage (single-threaded Julia) ---

using LibPQ, SQLite, DBInterface

@assert Threads.nthreads() == 1 "Run with 1 Julia thread, or use balanced OS-thread bracketing / a dedicated worker thread"
@assert VerdictFFI.thread_enter() == 0
try
    @assert VerdictFFI.protocol_version() == 1
    policy_vd = read("policy.vd", String)

    # PostgreSQL via LibPQ.jl
    pg_session = VerdictFFI.load_session(policy_vd; dialect = "postgres")
    try
        meta = VerdictFFI.describe(pg_session)
        println("Tables: ", [t.tableName for t in meta.tables])
        println("Actions: ", meta.actions)

        conn = LibPQ.Connection(ENV["DATABASE_URL"])
        try
            LibPQ.execute(conn, "SET TIME ZONE 'UTC'")
            bindings = Dict("now" => Dict("kind" => "int", "value" => "1735000000"))
            user_id = "00000000-0000-0000-0000-000000000001"
            doc_id = "00000000-0000-0000-0000-000000000002"

            allowed = VerdictFFI.authorize_pg(
                pg_session, conn;
                actor_type = "User", actor_id = user_id,
                action = "read",
                resource_type = "Document", resource_id = doc_id,
                runtime_bindings = bindings,
            )
            println("PG allowed: ", allowed)

            docs = VerdictFFI.enumerate_pg(
                pg_session, conn;
                actor_type = "User", actor_id = user_id,
                action = "read",
                resource_type = "Document",
                runtime_bindings = bindings,
            )
            println("PG enumerate: ", docs)

            kept = VerdictFFI.filter_pg(
                pg_session, conn;
                actor_type = "User", actor_id = user_id,
                action = "read",
                candidates = [
                    Dict("kind" => "identity", "entityType" => "Document", "id" => doc_id),
                    Dict("kind" => "identity", "entityType" => "Document", "id" => doc_id),
                ],
                runtime_bindings = bindings,
            )
            println("PG filter (order & duplicates preserved): ", kept)

            proof = VerdictFFI.prove_pg(
                pg_session, conn;
                predicate = "authorize",
                terms = [
                    Dict("kind" => "identity", "entityType" => "User", "id" => user_id),
                    Dict("kind" => "string", "value" => "read"),
                    Dict("kind" => "identity", "entityType" => "Document", "id" => doc_id),
                ],
                runtime_bindings = bindings,
            )
            println("PG proof: value=", proof.value, " steps=", proof.steps)

            rows = VerdictFFI.list_readable_docs_pg(
                pg_session, conn;
                tenant_id = "00000000-0000-0000-0000-000000000099",
                actor_type = "User", actor_id = user_id,
                action = "read",
                runtime_bindings = bindings,
            )
            println("PG sql.exists rows: ", length(rows))
        finally
            close(conn)
        end
    finally
        close(pg_session)
    end

    # SQLite via SQLite.jl (with automatic PRAGMA index metadata)
    sqlite_policy = replace(policy_vd,
        "@database(\"postgres\")" => "@database(\"sqlite\")",
        "\"uuid\"" => "\"text\"",
    )
    db = SQLite.DB(":memory:")
    DBInterface.execute(db, """
        CREATE TABLE memberships (
            user_id TEXT COLLATE BINARY NOT NULL,
            doc_id TEXT COLLATE BINARY NOT NULL,
            role TEXT COLLATE BINARY NOT NULL
        )
    """)
    DBInterface.execute(db, "CREATE INDEX idx_memberships_user ON memberships (user_id, doc_id)")
    DBInterface.execute(db, "INSERT INTO memberships VALUES ('alice', 'doc1', 'viewer')")

    # Load once to discover referenced tables, then reload with PRAGMA metadata
    probe = VerdictFFI.load_session(sqlite_policy; dialect = "sqlite")
    table_names = try
        unique(String[String(t.tableName) for t in VerdictFFI.describe(probe).tables])
    finally
        close(probe)
    end

    sqlite_tables = VerdictFFI.introspect_sqlite_tables(db, table_names)
    sqlite_session = VerdictFFI.load_session(sqlite_policy; dialect = "sqlite", tables = sqlite_tables)
    try
        allowed = VerdictFFI.authorize_sqlite(
            sqlite_session, db;
            actor_type = "User", actor_id = "alice",
            action = "read",
            resource_type = "Document", resource_id = "doc1",
            runtime_bindings = Dict("now" => Dict("kind" => "int", "value" => "1735000000")),
        )
        println("SQLite allowed: ", allowed)
    finally
        close(sqlite_session)
    end
finally
    VerdictFFI.thread_leave()
end
```
