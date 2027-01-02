#!/usr/bin/env node
import { conformanceArgs } from "./conformance-args.mjs";
import {
  mkdirSync,
  readdirSync,
  writeFileSync,
  existsSync,
  mkdtempSync,
  readFileSync,
  rmSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { analyzeQuality, runFanoutBenchmark } from "./quality.mjs";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { dirname, resolve } from "node:path";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..");
function conformanceCli() {
  if (process.env.VERDICT_CONFORMANCE_CLI) return resolve(process.env.VERDICT_CONFORMANCE_CLI);
  return resolve(root, "harness/node_modules/@useverdict/conformance/dist/cli.js");
}
const args = process.argv.slice(2),
  values = { suite: "scenarios", dialect: "pg", seeds: "25", "conformance-cli": conformanceCli() };
let json = false,
  skipBuild = false,
  update = false;
for (let i = 0; i < args.length; i++) {
  const a = args[i];
  if (a === "--update-snapshots") update = true;
  else if (a === "--json") json = true;
  else if (a === "--skip-build") skipBuild = true;
  else if (a === "--help") {
    console.log(
      "Usage: node harness/score.mjs [--suite scenarios|quality|snapshots|invariants|fuzz-invariants|fanout|prove-fanout|level1|level2|negative] [--dialect pg|sqlite] [--seeds N] [--update-snapshots] [--skip-build] [--postgres-url URL] [--conformance-cli PATH] [--json]",
    );
    process.exit(0);
  } else if (
    ["--suite", "--dialect", "--seeds", "--postgres-url", "--conformance-cli"].includes(a) &&
    args[i + 1]
  )
    values[a.slice(2)] = args[++i];
  else throw Error(`Unknown or incomplete argument: ${a}`);
}
if (
  ![
    "scenarios",
    "quality",
    "snapshots",
    "invariants",
    "fuzz-invariants",
    "fanout",
    "prove-fanout",
    "level1",
    "level2",
    "negative",
  ].includes(values.suite) ||
  !["pg", "sqlite"].includes(values.dialect) ||
  !/^[1-9]\d*$/.test(values.seeds)
)
  throw Error("Invalid suite, dialect, or seed count");
if (update && !["snapshots", "invariants"].includes(values.suite))
  throw Error("--update-snapshots requires --suite snapshots or invariants");
if (values.suite === "fanout" && values.dialect !== "pg")
  throw Error("Fanout requires --dialect pg");
const start = performance.now();
if (!skipBuild) {
  const build = spawnSync(
    "blood",
    ["--db", ".blood-db", "build", "verdict.stdio.main", "--dev", "-o", "bin/verdict-stdio"],
    { cwd: root, encoding: "utf8" },
  );
  if (build.status !== 0) {
    process.stderr.write(build.stderr || build.stdout || String(build.error));
    process.exit(build.status || 1);
  }
}
const compilerPath = resolve(root, "bin/verdict-stdio");
const postgresUrl = values["postgres-url"] ?? process.env.VERDICT_PG_TEST_URL;
const quality = values.suite === "quality";
const fanout = values.suite === "fanout";

if (["invariants", "fuzz-invariants"].includes(values.suite)) {
  const { runInvariants } = await import("./invariants.mjs");
  const report = await runInvariants({
    compilerPath,
    postgresUrl,
    dialect: values.dialect,
    update,
    fuzz: values.suite === "fuzz-invariants",
    seeds: args.includes("--seeds") ? Number(values.seeds) : 50,
  });
  console.log(JSON.stringify(report, null, json ? 0 : 2));
  process.exit(0);
}

if (values.suite === "prove-fanout") {
  const { runProve } = await import("./prove.mjs");
  const report = await runProve({
    compilerPath,
    postgresUrl,
    dialect: values.dialect,
    seeds: Number(values.seeds),
  });
  console.log(JSON.stringify(report, null, json ? 0 : 2));
  process.exit(0);
}

async function snapshots() {
  const { scenarios } = await import(resolve(dirname(values["conformance-cli"]), "scenarios.js"));
  const { proveFixtures } = await import("./prove.mjs");
  const scenariosList = scenarios(values.dialect);
  const bundles = [
    ...scenariosList,
    ...proveFixtures(values.dialect).map((bundle) => ({ ...bundle, groundFacts: [] })),
  ];
  const dir = resolve(root, "harness/sql-snapshots", values.dialect);
  const worker = spawnSync(
    process.execPath,
    [
      resolve(root, "harness/worker.mjs"),
      "--stdio",
      "--snapshots",
      "--dialect",
      values.dialect,
      "--compiler",
      compilerPath,
    ],
    {
      input: bundles.map((bundle) => JSON.stringify({ id: bundle.seed, bundle }) + "\n").join(""),
      encoding: "utf8",
      maxBuffer: 32 * 1024 * 1024,
    },
  );
  if (worker.status !== 0 || !worker.stdout.trim())
    throw (
      worker.error ??
      Error(worker.stderr || `Snapshot worker exited: ${worker.status}, ${worker.signal}`)
    );
  const responses = worker.stdout.trim().split("\n").map(JSON.parse);
  if (responses.length !== bundles.length) throw Error("Incomplete scenario output");
  const files = new Map();
  for (const [i, bundle] of bundles.entries()) {
    const response = responses[i];
    if (!response.ok || response.id !== bundle.seed)
      throw Error(bundle.seed + " " + JSON.stringify(response.error));
    const operations = response.requests.flatMap((r) => r.operations);
    const content =
      operations.map((op) => `-- op: ${op.id} | params: ${op.params}\n${op.sql}`).join("\n\n") +
      "\n";
    const file = i < scenariosList.length ? bundle.seed + ".sql" : "prove-fanout.sql";
    files.set(file, (files.get(file) ?? "") + content);
  }
  if (update) mkdirSync(dir, { recursive: true });
  const issues = [];
  let matched = 0;
  for (const [file, content] of files) {
    const path = resolve(dir, file);
    if (update) writeFileSync(path, content);
    if (!existsSync(path)) issues.push("Missing snapshot " + path);
    else if (readFileSync(path, "utf8") !== content) {
      const diff = spawnSync(
        "diff",
        ["-u", "--label", file, "--label", "emitted/" + file, path, "-"],
        { input: content, encoding: "utf8" },
      );
      issues.push(diff.stdout || "Snapshot differs " + path);
    } else matched++;
  }
  if (existsSync(dir)) {
    for (const file of readdirSync(dir)) {
      if (file.endsWith(".sql") && file !== "data-invariants.sql" && !files.has(file))
        issues.push("Unexpected snapshot " + file);
    }
  }
  const result = {
    suite: "snapshots",
    dialect: values.dialect,
    matched,
    total: files.size,
    issues,
    pass: !issues.length,
  };
  if (json) console.log(JSON.stringify(result));
  else {
    for (const issue of issues) console.error(issue);
    console.log(
      `${values.dialect} snapshots: ${matched}/${files.size} ${update ? "updated" : "matched"}`,
    );
  }
  process.exitCode = Number(!result.pass);
}

if (values.suite === "snapshots") {
  await snapshots();
  process.exit();
}

function scenarios(log) {
  const suite = quality ? "scenarios" : values.suite;
  // The conformance CLI parses shell-style quotes in its worker command.
  const q = (s) => `'${String(s).replaceAll("'", "'\\''")}'`;
  const worker = [
    process.execPath,
    resolve(root, "harness/worker.mjs"),
    suite === "negative" ? "--negative-stdio" : "--stdio",
    ...(suite === "negative" ? [] : ["--dialect", values.dialect]),
    "--compiler",
    compilerPath,
    ...(log ? ["--quality-log", log] : []),
    ...(values["postgres-url"] ? ["--postgres-url", values["postgres-url"]] : []),
  ]
    .map(q)
    .join(" ");
  const cmd = [resolve(values["conformance-cli"]), suite, "--worker", `blood=${worker}`, "--json"];
  cmd.push(...conformanceArgs(suite, values.dialect));
  if (suite !== "scenarios") cmd.push("--seeds", values.seeds);
  const run = spawnSync(process.execPath, cmd, {
    cwd: root,
    encoding: "utf8",
    maxBuffer: 32 * 1024 * 1024,
  });
  if (run.error) throw run.error;
  let report;
  try {
    report = JSON.parse(run.stdout);
  } catch {
    process.stderr.write(run.stderr || run.stdout || "No conformance report\n");
    process.exit(run.status || 1);
  }
  return { report, status: run.status || Number(report.fatal) };
}

function printGates(report) {
  const rows = [];
  const add = (metric, value, target, pass) =>
    rows.push([metric, String(value), target, pass === undefined ? "" : pass ? "PASS" : "FAIL"]);
  if (report.quality) {
    const q = report.quality;
    const d = q.depthAndBytes;
    add("Statements", q.statements, "info");
    add("meanSqlBytes", d.meanSqlBytes, "info");
    const { p95SqlBytes, maxSqlBytes } = q.compactnessBytes;
    add("p95SqlBytes", p95SqlBytes, "<= 8000", p95SqlBytes <= 8000);
    add("maxSqlBytes", maxSqlBytes, "<= 12000", maxSqlBytes <= 12000);
    add("meanUnionBranches", q.unionBranches.meanUnionBranches, "info");
    add("maxUnionBranches", q.unionBranches.maxUnionBranches, "<= 10", q.unionBranches.pass);
    const refs = q.repeatedTableRefs;
    add("maxRepeatedTableRefs", refs.maxRepeatedTableRefs, "<= 4", refs.pass);
    if (refs.table)
      add("Peak table references", [refs.scenario, refs.op, refs.table].join(" / "), "info");
    add("meanSubqueryDepth", d.meanSubqueryDepth, "<= 2.2", d.meanSubqueryDepth <= 2.2);
    for (const id of ["query_0", "query_1"])
      add("indexed-memberships " + id, d[id], "<= 1", d[id] <= 1);
    for (const group of [
      q.leafFences,
      q.redundantPredicates,
      q.flatJoinsAndPruning,
      q.readability,
    ]) {
      for (const [metric, value] of Object.entries(group)) {
        if (metric === "pass") continue;
        if (metric === "nonTrivial") add(metric, value, "info");
        else if (metric === "formattedPercent") add(metric, value + "%", "100%", value === 100);
        else add(metric, value, "0", value === 0);
      }
    }
  }
  for (const check of report.fanout?.checks ?? []) {
    add(
      check.workload + " / " + check.resource,
      JSON.stringify(check.actual) + " / " + check.actualRows,
      JSON.stringify(check.expected) + " / <= 50",
      check.pass,
    );
  }
  rows.unshift(["Metric / workload", "Value / rows", "Target / rows", "Gate"]);
  const widths = rows[0].map((_, i) => Math.max(...rows.map((row) => row[i].length)));
  for (const row of rows)
    console.log(
      row
        .map((cell, i) => cell.padEnd(widths[i]))
        .join("  ")
        .trimEnd(),
    );
}

const report = quality || fanout ? { suite: values.suite, dialect: values.dialect } : {};
let status = 0;
if (!fanout) {
  const dir = quality ? mkdtempSync(resolve(tmpdir(), "blood-quality-")) : null;
  try {
    const log = dir && resolve(dir, "samples");
    const run = scenarios(log);
    status = run.status;
    Object.assign(report, run.report);
    if (quality) {
      const vectors = report.vectors?.blood ?? {};
      const samples = existsSync(log)
        ? readFileSync(log, "utf8").trim().split("\n").map(JSON.parse)
        : [];
      for (const sample of samples) {
        const key = sample.scenario + "/" + sample.request + "/" + sample.id + "/";
        sample.maxSubqueryDepth = vectors[key]?.maxSubqueryDepth;
      }
      report.quality = analyzeQuality(samples, values.dialect);
      const complete =
        samples.length === Object.keys(vectors).length &&
        samples.every((s) => Number.isFinite(s.maxSubqueryDepth));
      if (!complete) report.issues.push("Incomplete SQL telemetry or shape vectors");
      if (!report.quality.pass || report.issues.length) status = 1;
    }
  } finally {
    if (dir) rmSync(dir, { recursive: true, force: true });
  }
}
if ((fanout || quality) && values.dialect === "pg") {
  report.fanout = await runFanoutBenchmark({ compilerPath, postgresUrl });
  if (!report.fanout.pass) status = 1;
}
if (quality || fanout) {
  report.pass = status === 0;
  if (json) console.log(JSON.stringify(report));
  else {
    if (quality)
      console.log(
        values.dialect +
          " scenarios: " +
          report.scores.blood.passed +
          "/" +
          report.requested +
          " passed",
      );
    for (const issue of report.issues ?? []) console.log(issue);
    printGates(report);
  }
} else if (json) console.log(JSON.stringify(report));
else {
  const score = report.scores?.blood ?? {};
  const issues = report.issues ?? [];
  const counts = {};
  for (const issue of issues) {
    const check = (issue.split(/\s+/)[2] ?? "unknown").split("/").at(-1);
    counts[check] = (counts[check] ?? 0) + 1;
  }
  const unsupported = counts.unsupported ?? score.unsupportedOperations ?? 0;
  console.log(
    `${values.suite}${values.suite === "negative" ? "" : ` (${values.dialect})`}: ${score.passed ?? 0} passed, ${score.failed ?? 0} failed, ${score.partial ?? 0} partial, ${score.skipped ?? 0} skipped; ${unsupported} unsupported operations`,
  );
  console.log(
    `Gate issues: ${
      Object.entries(counts)
        .map(([k, v]) => `${k}=${v}`)
        .join(", ") || "none"
    }`,
  );
  console.log(
    `Shape vectors: ${Object.keys(report.vectors ?? {}).length ? JSON.stringify(report.vectors) : "none"}`,
  );
  console.log(
    `Runtime: ${((performance.now() - start) / 1000).toFixed(2)}s (conformance ${((report.elapsedMs ?? 0) / 1000).toFixed(2)}s)`,
  );
}
process.exitCode = status;
