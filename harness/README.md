# Blood Conformance Harness

`harness/worker.mjs` bridges `@useverdict/conformance` to `bin/verdict-blood` over NDJSON stdio, executes emitted SQL against PostgreSQL 18 or in-memory SQLite (`node:sqlite`), and collects `EXPLAIN` telemetry. `harness/score.mjs` builds the Blood binary and runs the conformance CLI against it.

## Dependencies

Install harness dependencies with a hoisted layout so Node resolves `pg` and its transitive packages directly from `harness/node_modules`:

```sh
pnpm --dir harness install --node-linker=hoisted
```

Run the worker unit test (uses SQLite only; no database server required):

```sh
pnpm --dir harness test
```

## Running `node harness/score.mjs`

```sh
node harness/score.mjs [options]
```

| Option | Default | Description |
| --- | --- | --- |
| `--suite <name>` | `scenarios` | Conformance suite: `scenarios`, `level1`, `level2`, or `negative`. |
| `--dialect <name>` | `pg` | Target dialect: `pg` or `sqlite` (not passed to the CLI for `negative`). |
| `--seeds <N>` | `25` | Positive integer seed count passed for `level1`, `level2`, and `negative`. |
| `--skip-build` | off | Reuse existing `bin/verdict-blood` instead of running `blood build --dev -o bin/verdict-blood`. |
| `--postgres-url <URL>` | unset | PostgreSQL connection URL forwarded to `worker.mjs`, overriding `VERDICT_PG_TEST_URL`. |
| `--conformance-cli <PATH>` | `../verdict-conformance/packages/conformance/dist/cli.js` | Path to the `@useverdict/conformance` CLI entrypoint. |
| `--json` | off | Print the raw JSON conformance report instead of the summary. |
| `--help` | off | Print usage and exit. |

### Examples

```sh
# Default scenarios suite on PostgreSQL (builds bin/verdict-blood first)
node harness/score.mjs

# Reuse an existing build and inspect raw JSON output
node harness/score.mjs --suite scenarios --dialect pg --skip-build --json

# Run SQLite without a PostgreSQL server
node harness/score.mjs --suite scenarios --dialect sqlite

# Run seeded fuzz suites
node harness/score.mjs --suite level1 --dialect pg --seeds 200
node harness/score.mjs --suite negative --seeds 500
```

## PostgreSQL Configuration

For `--dialect pg`, `harness/worker.mjs` connects using `--postgres-url` if given, or falls back to the `VERDICT_PG_TEST_URL` environment variable. Each bundle runs inside a temporary schema (`fuzz_blood_<pid>_<rand>`) that is dropped with `CASCADE` on teardown.

To run against an ephemeral `postgres:18` container:

```sh
docker run --rm -d --name verdict-pg18 \
  -e POSTGRES_PASSWORD=postgres \
  -p 127.0.0.1:54329:5432 \
  postgres:18

export VERDICT_PG_TEST_URL="postgres://postgres:postgres@127.0.0.1:54329/postgres"
node harness/score.mjs --suite scenarios --dialect pg

docker stop verdict-pg18
```

SQLite suites run in memory via `node:sqlite` and do not use `VERDICT_PG_TEST_URL`.

## Expected Stub Failures

The bootstrap binary in `main.blood` tracks `load`/`unload` sessions but replies `{ "ok": true, "unsupported": true, "reason": "stub-unimplemented" }` to every `compile` request. `harness/worker.mjs` forwards that as `{ result: { kind: "unsupported", reason: "stub-unimplemented" } }`, so `scenarios`, `level1`, and `level2` report unsupported-operation failures (counted in `unsupported operations` and `Gate issues`) until compilation is implemented.

In `--negative-stdio` mode, the stub replies `{ "ok": true, "rejected": true, "errorName": "StubUnimplemented", "errorMessage": "stub" }` without parsing `.vd` input.
