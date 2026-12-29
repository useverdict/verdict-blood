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
| `--suite <name>` | `scenarios` | Conformance or quality suite: `scenarios`, `level1`, `level2`, `negative`, `quality` (`scenarios` + SQL quality gates, plus PG fan-out on `--dialect pg`), or `fanout` (`pg` only). |
| `--dialect <name>` | `pg` | Target dialect: `pg` or `sqlite` (not passed to the CLI for `negative`; `fanout` requires `pg`). |
| `--seeds <N>` | `25` | Positive integer seed count passed for `level1`, `level2`, and `negative`. |
| `--skip-build` | off | Reuse existing `bin/verdict-blood` instead of running `blood build --dev -o bin/verdict-blood`. |
| `--postgres-url <URL>` | unset | PostgreSQL connection URL forwarded to `worker.mjs`, overriding `VERDICT_PG_TEST_URL`. |
| `--conformance-cli <PATH>` | `../verdict-conformance/packages/conformance/dist/cli.js` | Path to the `@useverdict/conformance` CLI entrypoint. |
| `--json` | off | Print the raw JSON report (conformance, quality, and/or fan-out results) instead of the human-readable summary. |
| `--help` | off | Print usage and exit. |

`score.mjs` exits with a non-zero status on any conformance, SQL quality, or fan-out gate failure (as well as invalid arguments, such as `--suite fanout --dialect sqlite`).

### Examples

```sh
# Default scenarios suite on PostgreSQL (builds bin/verdict-blood first)
node harness/score.mjs

# Reuse an existing build and inspect raw JSON output
node harness/score.mjs --suite scenarios --dialect pg --skip-build --json

# Run SQLite without a PostgreSQL server
node harness/score.mjs --suite scenarios --dialect sqlite

# Run SQL quality gates (scenarios + quality checks; includes PG fan-out on pg)
node harness/score.mjs --suite quality --dialect pg
node harness/score.mjs --suite quality --dialect sqlite

# Run the PostgreSQL 18 fan-out suite standalone (pg only) with raw JSON output
node harness/score.mjs --suite fanout --dialect pg --json

# Run seeded fuzz suites
node harness/score.mjs --suite level1 --dialect pg --seeds 200
node harness/score.mjs --suite negative --seeds 500
```

## SQL Quality & Fan-Out Gates (Phase 5a)

`--suite quality` evaluates every emitted SQL statement (excluding `staticResult` zero-SQL responses) from `scenarios` against the SQL quality gates defined in [`SPEC.md`](../SPEC.md#41-sql-quality--scalability-gates), and also runs the PostgreSQL 18 fan-out suite when `--dialect pg` is selected. `--suite fanout` runs only the PostgreSQL 18 fan-out suite and requires `--dialect pg`.

- **Informational metrics:** UTF-8 SQL byte length (mean and nearest-rank p95).
- **Hard SQL quality gates:** mean `ShapeVector.maxSubqueryDepth <= 2.2` and `indexed-memberships` `query_0`/`query_1 <= 1`; zero `OFFSET 0` (PG) / `LIMIT -1` (SQLite) outside recursive CTEs and `sql.exists` semi-joins; zero redundant same-`WHERE` `col = <bind>` with `IS NOT NULL`, specialized action literal comparisons, or repeated outer bind filters; zero `SELECT * FROM (` wrappers, non-recursive `LATERAL (`, or boolean `SELECT DISTINCT 1 FROM (` queries; `100%` multiline formatting above 80 characters; zero `AS a<N>`, `AS preva<N>`, or `AS q` aliases on raw tables.
- **PostgreSQL 18 fan-out gates:** runs against indexed, `ANALYZE`d tables for the 5,000-edge folder hierarchy (`root -> 500 -> 4500`, `sub_1` with two leaves) and the 5,000-member `all_hands` group (`eng` containing `alice`). Every operation must return its exact expected result with `sum(Actual Rows)` (counted once per plan node) `<= 50`.

### M4 baseline

The existing `bin/verdict-blood` at `a1b248c` (SHA-256 `4a64eeec4ad551e156329d04ec3d6818b0f007cdd86f0e31bf2b5fd93b486f21`) passed all 19 scenarios per dialect. Both quality runs exited 1. PostgreSQL 18.1 ran with `PGOPTIONS="-c jit=off"` and default planner settings. The scorecard uses compiler SQL before the worker adds host candidate queries for `sql.exists`.

| Metric | Target | PostgreSQL | SQLite |
| --- | ---: | ---: | ---: |
| Scenarios passed | 19/19 | 19/19 | 19/19 |
| Statements | Info | 123 | 123 |
| meanSqlBytes | Info | 2666.829268292683 | 2447.5447154471544 |
| p95SqlBytes | Info | 19395 | 19537 |
| meanSubqueryDepth | ≤ 2.2 | 4.414634146341464 | 4.642276422764228 |
| indexed-memberships query_0 depth | ≤ 1 | 3 | 3 |
| indexed-memberships query_1 depth | ≤ 1 | 3 | 3 |
| leafFences | 0 | 912 | 0 |
| redundantPredicates | 0 | 1715 | 1796 |
| wrapperSelects | 0 | 144 | 180 |
| nonRecursiveLaterals | 0 | 848 | 0 |
| unprunedBooleans | 0 | 17 | 17 |
| opaqueAliases | 0 | 1017 | 1017 |
| Statements over 80 characters | Info | 123 | 123 |
| formattedPercent | 100% | 0% | 0% |

| PostgreSQL workload | Resource | Expected and actual result | Sum of Actual Rows | Gate (≤ 50) |
| --- | --- | --- | ---: | --- |
| folder-admin-point-check | leaf_1 | true | 1760.5 | Fail |
| folder-admin-point-check | orphan | false | 13340.67 | Fail |
| folder-small-enumerate | Folder | leaf_1, leaf_2, sub_1 | 14.84 | Pass |
| group-popular-doc-point-check | handbook | true | 15 | Pass |
| group-popular-doc-point-check | secret | false | 11.5 | Pass |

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
