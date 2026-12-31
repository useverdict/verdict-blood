# Verdict for Blood

[![BloodPkg](https://bloodpkg.org/badge/useverdict/verdict-blood.svg)](https://bloodpkg.org/pkg/useverdict/verdict-blood/)

[Verdict](https://useverdict.dev) is a logic-to-SQL compiler for authorization. It compiles declarative authorization rules into parameterized SQL that runs directly against existing PostgreSQL or SQLite tables.

This repository is an experimental implementation of the Verdict compiler in [Blood](https://blood-lang.org).

## How this was built

The Blood implementation was built entirely autonomously and with minimal architectural guidance or access to existing implementations (Go, TypeScript) as reference. Development was driven by observable contract testing and automated fitness heuristics:

- **Correctness:** Verdict's public [conformance suite](https://github.com/useverdict/verdict-conformance), combining randomized differential testing against a Lean 4–verified oracle, end-to-end authorization scenarios, and invalid-policy rejection tests.
- **SQL and query-plan quality:** The compiler contract in [`SPEC.md`](SPEC.md), automated checks for indexed lookups, bounded row scans under realistic fan-out, and query compactness, plus committed SQL snapshots.

Because Blood compiles to native static/shared libraries and WebAssembly without a garbage collector or external runtime, this project may also be considered as the host language for a future native & WebAssembly compiler core across host-language SDKs beyond Go and TypeScript.

## Ecosystem comparison

| Implementation | Status | `.vd` -> SQL (PG & SQLite) | Client SDK & DB drivers | Codegen & SQL inlining | Authoring CLI (`fmt`, `test`, `lsp`) |
| --- | --- | --- | --- | --- | --- |
| [`useverdict/verdict`](https://github.com/useverdict/verdict) (TypeScript) | Public | PostgreSQL & SQLite | Yes (`pg`, `postgres`, Drizzle, Kysely, Prisma, `node:sqlite`) | Yes (via Verdict CLI) | Yes (Verdict CLI / `@useverdict/cli`) |
| [`useverdict/verdict-go`](https://github.com/useverdict/verdict-go) (Go) | Public | PostgreSQL & SQLite | Yes (`pgx/v5`, `database/sql`) | Yes (`go tool verdict-gen`, `sqlgen`) | Uses Verdict CLI |
| Rust (`verdict-rs`) | In progress | Planned | Planned | Planned | Uses Verdict CLI |
| **`useverdict/verdict-blood`** (Blood) | **Experimental** | **PostgreSQL & SQLite** | **No** (standalone compiler only) | **No** | Uses Verdict CLI |

## Scope and boundaries

This repository implements **only the standalone `.vd` -> SQL compiler**:

- **Included:** `.vd` parsing and validation ([`LANGUAGE.md`](LANGUAGE.md)), PostgreSQL and SQLite SQL compilation (authorization checks, enumeration, filtering, proof witnesses, and embeddable SQL fragments), and the verification harness ([`harness/README.md`](harness/README.md)) with committed SQL snapshots.
- **Not included:** Database drivers or connection pools, runtime schema checks, typed client code generation, host-SQL inlining, or authoring tools (formatter, test runner, LSP).
- **Pre-alpha toolchain:** Built on pre-alpha Blood (`0.0.26`). Language syntax, standard libraries, and binaries are experimental and not intended for production use.

## Blood workspace

The `language/` package (`verdict.language`) parses and validates `.vd` policies with `caps: []`.
The root package `verdict` compiles policies with `caps: []`. The `stdio/` package
(`verdict.stdio`) handles NDJSON over stdio. The `cabi/` package (`verdict.cabi`)
exports the C and WebAssembly ABI.

From a Blood project, add the library with a release tag that includes the workspace.
Replace `vX.Y.Z` with that tag.

```sh
blood pkg add github:useverdict/verdict-blood@vX.Y.Z
blood check
```

The dependency needs no host capabilities or FFI permission. Use `verdict.load`
with a `verdict.Request` to create a session. Call `verdict.describe` for policy
metadata and `verdict.compile` with the mutable session and a query request.
Use `verdict.decode_proof` to decode proof rows.

## Quick start

### Prerequisites

- [Blood](https://blood-lang.org) `0.0.26` with Clang 16+ (`clang`, `lld`)
- Node.js 24+ and pnpm 12+ (for the verification harness)
- PostgreSQL 18 (optional, for live PostgreSQL verification)

### Build and verify

```sh
# Build and test the Blood compiler
blood test
blood check
blood lint
blood build verdict.stdio.main --dev -o bin/verdict-stdio

# Install the verification harness and verify SQL snapshots (no database required)
pnpm --dir harness install --node-linker=hoisted
pnpm --dir harness test
node harness/score.mjs --suite snapshots --dialect pg --skip-build
node harness/score.mjs --suite snapshots --dialect sqlite --skip-build

# Run in-memory SQLite conformance and SQL-quality checks
node harness/score.mjs --suite quality --dialect sqlite --skip-build
```

See [`SPEC.md`](SPEC.md) for the compiler protocol and [`harness/README.md`](harness/README.md) for PostgreSQL setup, randomized fuzzing, and snapshot updates.

## C FFI and bindings

Host languages can embed the compiler in-process via the C shared library (`libverdict` + `verdict.h`), as a standalone zero-import WebAssembly module (`verdict.wasm`), or over stdin/stdout via the NDJSON stdio binary. Prebuilt tagged [GitHub Releases](https://github.com/useverdict/verdict-blood/releases) publish per-target tarballs (`linux-x86_64`, `linux-aarch64`, `macos-arm64`, `wasm32`) alongside `SHA256SUMS.txt` for pinning builds. See [`BINDING_GUIDE.md`](BINDING_GUIDE.md) for the C and WebAssembly ABI references, download verification, and host-integration guide.

For dynamic proofs, pass the SQL result rows to `verdict_decode_proof` in C or WebAssembly, or send `decodeProof` over NDJSON. All three interfaces use the same [witness selection rules](SPEC.md#proof-results).

The `verdict-blood-<tag>-wasm32.tar.gz` release includes `verdict.wasm`. To build it locally, run

```sh
blood build verdict.cabi --release --opt z --target wasm32-unknown-unknown --emit cdylib -o bin/verdict.wasm
```

## Status and contributing

This repository is an experimental research prototype; pre-alpha `v0.x` releases are not intended for production use and may change incompatibly between tags.

We are not actively seeking external pull requests at this stage, though bug reports, SQL-plan feedback, and discussion are welcome—see [CONTRIBUTING.md](CONTRIBUTING.md).

- **License:** [Apache-2.0](LICENSE) — see [NOTICE](NOTICE) for copyright and trademark terms.
- **Security:** Report vulnerabilities privately per [SECURITY.md](SECURITY.md).
- **Community:** [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).
