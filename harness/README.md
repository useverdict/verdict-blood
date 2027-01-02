# Blood Conformance Harness

`harness/worker.mjs` bridges `@useverdict/conformance` to `bin/verdict-stdio` over NDJSON stdio, executes emitted SQL against PostgreSQL 18 or in-memory SQLite (`node:sqlite`), and collects `EXPLAIN` telemetry. `harness/score.mjs` builds the Blood binary and runs the conformance CLI against it.

The harness builds `verdict.stdio.main` from `stdio/`. The C and Wasm smoke tests
use `blood build verdict.cabi` with the target flags in the
[binding guide](../BINDING_GUIDE.md). Both packages depend on the pure root
library. Blood consumers can use `blood pkg add github:useverdict/verdict-blood@vX.Y.Z`
with a workspace release tag and `caps: []`.

## Dependencies

Install harness dependencies with a hoisted layout so Node resolves `pg` and its transitive packages directly from `harness/node_modules`:

```sh
pnpm --dir harness install --node-linker=hoisted
```

Run the worker unit test (uses SQLite only; no database server required):

```sh
pnpm --dir harness test
```

Run the seven-suite conformance report with `pnpm --dir harness conformance` (smoke) or `pnpm --dir harness conformance full`. Set `VERDICT_PG_TEST_URL` for PostgreSQL and `CONFORMANCE_REPORT_DIR` to save the JSON report and Markdown summary. Add `--build` to rebuild the compiler.

## Running `node harness/score.mjs`

```sh
node harness/score.mjs [options]
```

| Option                     | Default                                                    | Description                                                                                                                                                                                                                                                                     |
| -------------------------- | ---------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `--suite <name>`           | `scenarios`                                                | Conformance or quality suite: `scenarios`, `level1`, `level2`, `negative`, `quality` (`scenarios` + SQL quality gates, plus PG fan-out on `--dialect pg`), `snapshots` (compare compiler SQL), `invariants` (Z3 translation validation, SQL/`EXPLAIN` checks, and `data-invariants.sql` snapshots), `fuzz-invariants` (mined and forward differential invariant fuzzing plus context-session checks), `fanout` (`pg` only), or `prove-fanout` (proof benchmarks and extended fuzzing). |
| `--update-snapshots`       | off                                                        | Regenerate the selected dialect’s snapshots with `--suite snapshots` or `--suite invariants`.                                                                                                                                                                                                           |
| `--dialect <name>`         | `pg`                                                       | Target dialect: `pg` or `sqlite` (not passed to the stdio binary for `negative`; `fanout` requires `pg`).                                                                                                                                                                                |
| `--seeds <N>`              | `25` (`50` for `fuzz-invariants`)                          | Positive integer seed count passed for `level1`, `level2`, `negative`, `prove-fanout`, and `fuzz-invariants`.                                                                                                                                                                                      |
| `--skip-build`             | off                                                        | Reuse existing `bin/verdict-stdio` instead of running `blood build verdict.stdio.main --dev -o bin/verdict-stdio`.                                                                                                                                                                                 |
| `--postgres-url <URL>`     | unset                                                      | PostgreSQL connection URL forwarded to `worker.mjs`, overriding `VERDICT_PG_TEST_URL`.                                                                                                                                                                                          |
| `--conformance-cli <PATH>` | `harness/node_modules/@useverdict/conformance/dist/cli.js` | Path to the `@useverdict/conformance` CLI entrypoint (also overridable via `VERDICT_CONFORMANCE_CLI`).                                                                                                                                                                          |
| `--json`                   | off                                                        | Print the raw JSON report (conformance, quality, and/or fan-out results) instead of the human-readable summary.                                                                                                                                                                 |
| `--help`                   | off                                                        | Print usage and exit.                                                                                                                                                                                                                                                           |

`score.mjs` exits with a non-zero status on any conformance, SQL quality, or fan-out gate failure (as well as invalid arguments, such as `--suite fanout --dialect sqlite`).

### Proof benchmarks

```sh
node harness/score.mjs --suite prove-fanout --dialect pg
node harness/score.mjs --suite prove-fanout --dialect sqlite
```

The proof fixtures report median query time over seven executions (`ms`), excluding witness assembly and verification. PostgreSQL also reports the median `EXPLAIN ANALYZE` execution time and the sum of Actual Rows across that plan. `bytes` measures SQL text. `wireRows` counts returned rows and `wireBytes` estimates the UTF-8 size of column values, serializing decoded JSON without whitespace and excluding protocol framing. The worker sends [proof edges](../SPEC.md#proof-results) to the compiler with `decodeProof` before checking the witness.

The suite checks grounded witnesses against `verifyProofWitness`. For denied authorization it checks the oracle's authorization decision and requires an empty witness. It runs both conformance generators with extended operations enabled for seeds 1 through `--seeds`.

PostgreSQL 18 reports the sum of each plan node's `Actual Rows` once, including fractional averages (`actualRows`), and the server's analyzed execution time (`executionMs`). The diamond must stay below 5,000 summed rows. SQLite reports the query plan and elapsed time for preparation and execution (`ms`).

The table compares recursive edge replay gated on any matching goal with candidate-gated replay across all eight fixtures on PostgreSQL 18.1 and Node 24.18.1 (`ms` and `executionMs` are seven-run medians; timing varies with host load). Candidate gating tags each `proof_goals` row with its candidate index and restricts each recursive proof edge arm to candidates that reference the walk directly or through another walk. On `direct`, where only the non-recursive `share` candidate matches, wire rows drop from 49 to 1 and PostgreSQL `actualRows` from 402.38 to 137.38.

| Workload |       PG ms | PG executionMs |   PG actualRows |  PG SQL bytes |   SQLite ms | SQLite SQL bytes | Wire rows |
| -------- | ----------: | -------------: | --------------: | ------------: | ----------: | ---------------: | --------: |
| diamond  | 0.56 → 0.57 |  0.192 → 0.199 | 374.38 → 375.38 | 2,295 → 2,368 | 0.18 → 0.18 |    2,184 → 2,257 |   49 → 49 |
| miss     | 0.27 → 0.27 |  0.087 → 0.088 | 104.38 → 104.38 | 2,295 → 2,368 | 0.11 → 0.12 |    2,184 → 2,257 |     0 → 0 |
| lineage  | 0.53 → 0.67 |  0.205 → 0.263 | 402.38 → 403.38 | 2,991 → 3,080 | 0.21 → 0.21 |    2,835 → 2,924 |   49 → 49 |
| direct   | 0.49 → 0.62 |  0.204 → 0.179 | 402.38 → 137.38 | 2,991 → 3,080 | 0.20 → 0.16 |    2,835 → 2,924 |    49 → 1 |
| denied   | 0.42 → 0.72 |  0.091 → 0.149 | 123.21 → 123.21 | 4,042 → 4,131 | 0.27 → 0.26 |    3,799 → 3,888 |     0 → 0 |
| cycle    | 0.92 → 1.18 |  1.018 → 1.149 |   2,293 → 2,294 | 2,295 → 2,368 | 0.47 → 0.45 |    2,184 → 2,257 |   18 → 18 |
| cycle96  | 4.37 → 4.77 |  6.000 → 6.252 |   2,933 → 2,934 | 2,295 → 2,368 | 0.84 → 0.56 |    2,184 → 2,257 |   98 → 98 |
| mutual   | 1.00 → 1.29 |  0.618 → 0.741 | 991.32 → 992.32 | 3,690 → 3,809 | 0.42 → 0.31 |    3,550 → 3,669 | 148 → 148 |

The 12-layer diamond has 4,096 paths to one goal. `cycle` and `cycle96` are 16-hop and 96-hop cyclic chains with 1,024 disconnected edges. `mutual` covers mutually recursive `reach` and `mirror` rules. Wire rows match between PostgreSQL and SQLite for every workload.

### Scenario SQL snapshots

Run the snapshot suite without a database connection. The suite compiles all 19 scenarios in request order and compares the output with `harness/sql-snapshots/<dialect>/<scenario>.sql`. Each operation starts with `-- op: <id> | params: <count>`. Static decisions use `-- <static>` in place of SQL. A missing or unexpected file or a SQL difference fails the run. The suite prints a unified diff for changed files.

```sh
node harness/score.mjs --suite snapshots --dialect pg
node harness/score.mjs --suite snapshots --dialect sqlite
```

For an intentional SQL change, append `--update-snapshots` to each command and review the resulting Git diff.

### Data invariant verification and fuzzing

```sh
node harness/score.mjs --suite invariants --dialect pg
node harness/score.mjs --suite invariants --dialect sqlite
node harness/score.mjs --suite fuzz-invariants --dialect pg
node harness/score.mjs --suite fuzz-invariants --dialect sqlite --seeds 50
```

- **`--suite invariants`:** runs Z3 translation validation via `@useverdict/verify` (`diffPrograms`) on 19 handcrafted fixtures (including `contextModes` `"present"` and `"absent"` cases) and 25 seeded random policies, verifying semantic equivalence between the input policy and `inspectOptimized` output across all seven logical rewrite kinds (`egd_unify`, `self_join_elide`, `branch_cull`, `deny_prune`, `tgd_elide`, `union_subsume`, `context_elide`), plus 5 negative mutation checks expecting counterexamples. It also verifies `auditInvariant` violation queries across clean and violating database states, checks assumption-backed proof witnesses, compares baseline and optimized SQL and `EXPLAIN` index usage across the showcase fixtures (including `distinct_elide` on `@primary_key`-mapped tables, requiring PostgreSQL 18 on `--dialect pg`), and checks `harness/sql-snapshots/<dialect>/data-invariants.sql`. Pass `--update-snapshots` to regenerate `data-invariants.sql` for the selected dialect.
- **`--suite fuzz-invariants`:** runs context-session cardinality stress tests (`[]`, `[one]`, `[one, two]`, `[]` and independent multi-context isolation) alongside mined (`level1` and `level2` conformance bundles) and forward differential fuzzing across PostgreSQL 18 and SQLite for seeds `1` through `--seeds` (default `50`, `3 * N + 5` bundles total). Every operation (`authorize`, `enumerate`, `filter`, `query`, `sql.isAuthorized`, `sql.authorizedIds`, `prove`) must match across baseline, optimized, and `@useverdict/oracle` evaluation, with `prove` witnesses checked by `verifyProofWitness` and assumption-entailment verification.

Both suites print a JSON report (`--json` omits indentation) and exit non-zero on failure.

### Examples

```sh
# Default scenarios suite on PostgreSQL (builds bin/verdict-stdio first)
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
- **Tier 1 SQL quality gates:** mean `ShapeVector.maxSubqueryDepth <= 2.2` and `indexed-memberships` `query_0`/`query_1 <= 1`; zero `OFFSET 0` (PG) / `LIMIT -1` (SQLite) outside recursive CTEs and `sql.isAuthorized` semi-joins; zero redundant `IS NOT NULL` checks paired with strict comparisons or `IN` in the same conjunction, specialized action literal comparisons, or repeated outer bind filters; zero `SELECT * FROM (` wrappers, non-recursive `LATERAL (`, boolean `SELECT DISTINCT 1 FROM (` queries, projection aliases inside `EXISTS`, or PostgreSQL escape strings without backslashes; `100%` multiline formatting above 80 characters; zero `AS a<N>`, `AS preva<N>`, or `AS q` aliases on raw tables.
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
