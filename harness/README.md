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
| `--suite <name>` | `scenarios` | Conformance or quality suite: `scenarios`, `level1`, `level2`, `negative`, `quality` (`scenarios` + SQL quality gates, plus PG fan-out on `--dialect pg`), `snapshots` (compare compiler SQL), `fanout` (`pg` only), or `prove-fanout` (proof benchmarks and extended fuzzing). |
| `--update-snapshots` | off | Regenerate the selected dialect’s snapshots with `--suite snapshots`. |
| `--dialect <name>` | `pg` | Target dialect: `pg` or `sqlite` (not passed to the CLI for `negative`; `fanout` requires `pg`). |
| `--seeds <N>` | `25` | Positive integer seed count passed for `level1`, `level2`, `negative`, and `prove-fanout`. |
| `--skip-build` | off | Reuse existing `bin/verdict-blood` instead of running `blood build --dev -o bin/verdict-blood`. |
| `--postgres-url <URL>` | unset | PostgreSQL connection URL forwarded to `worker.mjs`, overriding `VERDICT_PG_TEST_URL`. |
| `--conformance-cli <PATH>` | `harness/node_modules/@useverdict/conformance/dist/cli.js` | Path to the `@useverdict/conformance` CLI entrypoint (also overridable via `VERDICT_CONFORMANCE_CLI`). |
| `--json` | off | Print the raw JSON report (conformance, quality, and/or fan-out results) instead of the human-readable summary. |
| `--help` | off | Print usage and exit. |

`score.mjs` exits with a non-zero status on any conformance, SQL quality, or fan-out gate failure (as well as invalid arguments, such as `--suite fanout --dialect sqlite`).

### Proof benchmarks

```sh
node harness/score.mjs --suite prove-fanout --dialect pg
node harness/score.mjs --suite prove-fanout --dialect sqlite
```

The suite checks grounded witnesses against `verifyProofWitness`. For denied authorization it checks the oracle's authorization decision and requires an empty witness. It runs both conformance generators with extended operations enabled for seeds 1 through `--seeds`.

PostgreSQL 18 reports the sum of each plan node's `Actual Rows` once, including fractional averages, and the server's analyzed execution time. The diamond must stay below 5,000 summed rows. SQLite reports the query plan and elapsed time for preparation and execution. The results below are single runs on PostgreSQL 18.1 and Node 24.18.1. Timing varies with host load.

| Workload | PG rows | PG ms | SQLite ms | PG SQL bytes | SQLite SQL bytes |
| --- | ---: | ---: | ---: | ---: | ---: |
| diamond | 23,466 → 1,152 | 590.71 → 1.31 | 856.34 → 0.91 | 3,597 → 4,706 | 4,297 → 4,511 |
| miss | 15,270 → 105 | 601.68 → 0.43 | 706.69 → 0.42 | 3,597 → 4,706 | 4,297 → 4,511 |
| lineage | 64,594 → 1,438 | 973.98 → 4.40 | 977.53 → 0.87 | 6,064 → 6,429 | 7,082 → 6,441 |
| direct | 39,856 → 221 | 599.46 → 0.27 | 827.16 → 6.34 | 6,064 → 6,429 | 7,082 → 6,441 |
| denied | 10,384 → 155 | 398.69 → 0.35 | 963.44 → 2.92 | 9,661 → 8,614 | 10,562 → 8,623 |
| cycle | 1,179 → 3,953 | 3.25 → 8.38 | 1.59 → 2.46 | 3,597 → 4,706 | 4,297 → 4,511 |

The arrows compare the original path enumeration with native reachability and predecessor recovery. The 12-layer diamond has 4,096 paths to one goal. The cyclic chain has 16 hops and 1,024 disconnected edges. The depth pass bounds recovery by the number of reachable keys, so cycles can revisit a key at different depths. The mutual recursion case was added after the baseline.

### Scenario SQL snapshots

Run the snapshot suite without a database connection. The suite compiles all 19 scenarios in request order and compares the output with `harness/sql-snapshots/<dialect>/<scenario>.sql`. Each operation starts with `-- op: <id> | params: <count>`. Static decisions use `-- <static>` in place of SQL. A missing or unexpected file or a SQL difference fails the run. The suite prints a unified diff for changed files.

```sh
node harness/score.mjs --suite snapshots --dialect pg
node harness/score.mjs --suite snapshots --dialect sqlite
```

For an intentional SQL change, append `--update-snapshots` to each command and review the resulting Git diff.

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

## SQL Quality, Compactness & Fan-Out Gates

`--suite quality` evaluates every emitted SQL statement across the 19 scenarios (`123` emitted SQL statements per dialect, excluding `staticResult` zero-SQL responses) against the Tier 1 SQL quality and Tier 2 compactness gates defined in [`SPEC.md`](../SPEC.md#41-sql-quality--scalability-gates), and also runs the PostgreSQL 18 fan-out suite when `--dialect pg` is selected. `--suite fanout` runs only the PostgreSQL 18 fan-out suite and requires `--dialect pg`.

- **Informational metrics:** UTF-8 SQL byte length (`mean`) and `UNION`/`UNION ALL` separator count (`mean`).
- **Tier 1 SQL quality gates:** mean `ShapeVector.maxSubqueryDepth <= 2.2` and `indexed-memberships` `query_0`/`query_1 <= 1`; zero `OFFSET 0` (PG) / `LIMIT -1` (SQLite) outside recursive CTEs and `sql.exists` semi-joins; zero redundant `IS NOT NULL` checks paired with strict comparisons or `IN` in the same conjunction, specialized action literal comparisons, or repeated outer bind filters; zero `SELECT * FROM (` wrappers, non-recursive `LATERAL (`, boolean `SELECT DISTINCT 1 FROM (` queries, projection aliases inside `EXISTS`, or PostgreSQL escape strings without backslashes; `100%` multiline formatting above 80 characters; zero `AS a<N>`, `AS preva<N>`, or `AS q` aliases on raw tables.
- **Tier 2 compactness gates:**
  - `compactnessBytes`: nearest-rank UTF-8 byte length `p95 <= 8000` and `max <= 12000`.
  - `unionBranches`: `max <= 10` `UNION` and `UNION ALL` separators per emitted SQL statement (`mean` informational).
  - `repeatedTableRefs`: `<= 4` references per physical table per statement in `FROM`/`JOIN` clauses, excluding CTEs (reports `scenario`, `op`, and `table`).
- **PostgreSQL 18 fan-out gates:** runs against indexed, `ANALYZE`d tables for:
  - the 5,000-edge folder hierarchy (`root -> 500 -> 4500`, `sub_1` with two leaves),
  - the 5,000-member `all_hands` group (`eng` containing `alice`), and
  - Case D (`multi-branch-lineage-point-check`): 5,000 active users and 5,000 items in `org_1`, 500 suspended users (excluding `alice`), `root` + self item lineage, and 5,000 rows each in `item_shares`, `team_roles`, and `team_shares`; active, unsuspended `alice` in `org_1` checking `view` via direct `viewer`/`editor` share (`editor` on `anc_1` -> `target_1`: `true`), team `member`/`lead` role with `viewer`/`editor` team share (`lead` in `team_1` with `viewer` share on `anc_2` -> `target_2`: `true`), and unshared item (`false`).

  Every fan-out check must return its exact expected result with `sum(Actual Rows)` (counted once per plan node) `<= 50`.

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
