import { conformanceArgs } from "./conformance-args.mjs";
import { spawnSync } from "node:child_process";
import { appendFileSync, existsSync, mkdirSync, renameSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import {
  buildConformanceReport,
  formatWorkflowAnnotation,
  renderJobSummary,
  shouldFailConformance,
} from "./conformance-report.mjs";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const args = process.argv.slice(2);
const mode = args.find((a) => a !== "--build") ?? "smoke";
if (
  !["smoke", "full"].includes(mode) ||
  args.some((a) => !["smoke", "full", "--build"].includes(a)) ||
  args.filter((a) => a !== "--build").length > 1
)
  throw Error("Expected smoke or full and optional --build");
const compiler = join(root, "bin/verdict-stdio");
let buildError;
if (args.includes("--build") || !existsSync(compiler)) {
  const result = spawnSync("blood", ["build", "verdict.stdio.main", "--dev", "-o", compiler], {
    cwd: root,
    encoding: "utf8",
  });
  if (result.status !== 0) buildError = result.stderr || result.error?.message || "Build failed";
}
const cli = join(root, "harness/node_modules/@useverdict/conformance/dist/cli.js");
const quote = (s) => `'${String(s).replaceAll("'", "'\\''")}'`;
const definitions = [
  ["level1-pg", "Level 1 PostgreSQL", "level1", "pg"],
  ["level1-sqlite", "Level 1 SQLite", "level1", "sqlite"],
  ["level2-pg", "Level 2 PostgreSQL", "level2", "pg"],
  ["level2-sqlite", "Level 2 SQLite", "level2", "sqlite"],
  ["scenarios-pg", "PostgreSQL scenarios", "scenarios", "pg"],
  ["scenarios-sqlite", "SQLite scenarios", "scenarios", "sqlite"],
  ["negative", "Negative strict", "negative", null],
];
let smokeFailed = false;
if (mode === "full" && process.env.CONFORMANCE_REPORT_DIR) {
  const smoke = spawnSync(process.execPath, [fileURLToPath(import.meta.url), "smoke"], {
    cwd: root,
    env: { ...process.env, GITHUB_STEP_SUMMARY: "" },
    stdio: "inherit",
  });
  smokeFailed = smoke.status !== 0;
  const smokePath = join(process.env.CONFORMANCE_REPORT_DIR, "conformance-report.json");
  if (existsSync(smokePath))
    renameSync(smokePath, join(process.env.CONFORMANCE_REPORT_DIR, "conformance-smoke.json"));
}
const start = performance.now();
const suites = definitions.map(([id, label, suite, dialect]) => {
  const requested =
    suite === "scenarios"
      ? 19
      : suite === "negative"
        ? mode === "smoke"
          ? 200
          : 500
        : mode === "smoke"
          ? 25
          : 250;
  const target = dialect ? `blood-${dialect}` : "blood-negative";
  const worker = [
    process.execPath,
    join(root, "harness/worker.mjs"),
    dialect ? "--stdio" : "--negative-stdio",
    ...(dialect ? ["--dialect", dialect] : []),
    "--compiler",
    compiler,
  ]
    .map(quote)
    .join(" ");
  const cliArgs = [
    cli,
    suite,
    "--worker",
    `${target}=${worker}`,
    "--json",
    ...conformanceArgs(suite, dialect),
    ...(suite === "scenarios" ? [] : ["--seeds", String(requested)]),
  ];
  console.log(`==> ${label} (${requested})`);
  const started = performance.now();
  const result = buildError
    ? { error: Error(buildError) }
    : spawnSync(process.execPath, cliArgs, {
        cwd: root,
        encoding: "utf8",
        maxBuffer: 128 * 1024 * 1024,
      });
  let summary,
    diagnostics = [result.stderr, result.error?.message].filter(Boolean);
  try {
    if (result.error || result.signal)
      throw Error(result.error?.message ?? `Terminated by ${result.signal}`);
    summary = JSON.parse(result.stdout);
    const score = summary.scores?.[target];
    if (
      summary.requested !== requested ||
      !Number.isSafeInteger(summary.completed) ||
      summary.completed < 0 ||
      summary.completed > requested ||
      typeof summary.fatal !== "boolean" ||
      !score ||
      !["passed", "failed"].every((k) => Number.isSafeInteger(score[k]) && score[k] >= 0) ||
      (score.partial !== undefined &&
        (!Number.isSafeInteger(score.partial) || score.partial < 0)) ||
      (score.skipped !== undefined &&
        (!Number.isSafeInteger(score.skipped) || score.skipped < 0)) ||
      score.passed + score.failed + (score.partial ?? 0) + (score.skipped ?? 0) !==
        summary.completed ||
      (dialect && !Array.isArray(summary.issues))
    )
      throw Error("Invalid campaign summary");
    diagnostics.push(...(summary.issues ?? []));
  } catch (error) {
    diagnostics.push(`Invalid or missing suite JSON: ${error.message}`);
    summary = {
      completed: 0,
      fatal: true,
      scores: {
        [target]: { passed: 0, failed: 0, skipped: 0, signatures: { "suite-execution-failed": 1 } },
      },
    };
  }
  const score = summary.scores[target];
  const counts = {
    passed: score.passed,
    partial: score.partial ?? 0,
    knownFailed: 0,
    newFailed: score.failed,
    skipped: score.skipped ?? 0,
  };
  const completed = Object.values(counts).reduce((a, b) => a + b, 0);
  const elapsedMs = performance.now() - started;
  console.log(
    `${label}: ${completed}/${requested}, ${counts.newFailed} failed (${(elapsedMs / 1000).toFixed(1)}s)`,
  );
  return {
    id,
    label,
    requested,
    completed: summary.completed,
    elapsedMs,
    fatal: summary.fatal || !!result.error || !!result.signal || !!summary.issues?.length,
    exitCode: result.status ?? 1,
    diagnostics,
    targets: [
      {
        target,
        suiteId: id,
        suiteLabel: label,
        requested,
        completed,
        ...counts,
        signatures: score.signatures ?? {},
      },
    ],
  };
});
const report = buildConformanceReport({
  mode,
  headSha: process.env.GITHUB_SHA,
  prNumber: Number(process.env.CONFORMANCE_PR_NUMBER) || null,
  elapsedMs: performance.now() - start,
  suites,
});
const summary = renderJobSummary(report, { headSha: process.env.GITHUB_SHA }) + "\n";
if (process.env.CONFORMANCE_REPORT_DIR) {
  mkdirSync(process.env.CONFORMANCE_REPORT_DIR, { recursive: true });
  writeFileSync(
    join(process.env.CONFORMANCE_REPORT_DIR, "conformance-report.json"),
    JSON.stringify(report, null, 2) + "\n",
  );
  writeFileSync(join(process.env.CONFORMANCE_REPORT_DIR, "summary.md"), summary);
}
if (process.env.GITHUB_STEP_SUMMARY) appendFileSync(process.env.GITHUB_STEP_SUMMARY, summary);
console.log(formatWorkflowAnnotation(report));
if (smokeFailed || shouldFailConformance(report)) process.exitCode = 1;
