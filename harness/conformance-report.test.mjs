import test from "node:test";
import assert from "node:assert/strict";
import { extractReportZip } from "./conformance-report.mjs";

test("rejects an invalid artifact archive", () => {
  assert.throws(() => extractReportZip(Buffer.from("invalid")));
});

import { deflateRawSync } from "node:zlib";
import {
  buildConformanceReport,
  parseConformanceReport,
  renderConformanceComment,
  renderJobSummary,
  shouldFailConformance,
  findBaseline,
  readArtifact,
  upsertConformanceComment,
  COMMENT_MARKER,
} from "./conformance-report.mjs";

function report(failed = 0) {
  return buildConformanceReport({
    mode: "smoke",
    elapsedMs: 42,
    suites: [
      {
        id: "level1-pg",
        label: "Level 1",
        requested: 2,
        completed: 2,
        elapsedMs: 42,
        fatal: false,
        exitCode: 0,
        targets: [
          {
            target: "blood-pg",
            suiteId: "level1-pg",
            suiteLabel: "Level 1",
            requested: 2,
            completed: 2,
            passed: 2 - failed,
            newFailed: failed,
            skipped: 0,
            signatures: failed ? { mismatch: 1 } : {},
          },
        ],
      },
    ],
  });
}
function zip(name, text, compress = true) {
  const n = Buffer.from(name),
    raw = Buffer.from(text),
    data = compress ? deflateRawSync(raw) : raw;
  const local = Buffer.alloc(30),
    central = Buffer.alloc(46),
    end = Buffer.alloc(22);
  local.writeUInt32LE(0x04034b50);
  local.writeUInt16LE(compress ? 8 : 0, 8);
  local.writeUInt32LE(data.length, 18);
  local.writeUInt32LE(raw.length, 22);
  local.writeUInt16LE(n.length, 26);
  central.writeUInt32LE(0x02014b50);
  central.writeUInt16LE(compress ? 8 : 0, 10);
  central.writeUInt32LE(data.length, 20);
  central.writeUInt32LE(raw.length, 24);
  central.writeUInt16LE(n.length, 28);
  const offset = local.length + n.length + data.length,
    size = central.length + n.length;
  end.writeUInt32LE(0x06054b50);
  end.writeUInt16LE(1, 8);
  end.writeUInt16LE(1, 10);
  end.writeUInt32LE(size, 12);
  end.writeUInt32LE(offset, 16);
  return Buffer.concat([local, n, data, central, n, end]);
}
test("extracts stored and deflated reports and rejects other filenames and truncated archives", () => {
  for (const compressed of [true, false])
    assert.equal(
      extractReportZip(zip("conformance-report.json", '{"ok":true}', compressed)),
      '{"ok":true}',
    );
  assert.throws(() => extractReportZip(zip("../conformance-report.json", "{}")));
  assert.throws(() => extractReportZip(zip("conformance-report.json", "{}").subarray(0, 20)));
});
test("validates counts, detects failures, and renders deltas and job summary", () => {
  const passing = report(),
    failed = report(1);
  assert.equal(shouldFailConformance(passing), false);
  assert.equal(shouldFailConformance(failed), true);
  assert.match(
    renderConformanceComment(failed, passing, { baseRef: "feature/base" }),
    /\+1 new failed/,
  );
  assert.match(renderJobSummary(passing), /2 passed/);
  assert.throws(() =>
    parseConformanceReport({ ...passing, suites: [{ ...passing.suites[0], completed: 3 }] }),
  );
});
test("baseline lookup uses the supplied branch and skips missing artifacts", async () => {
  const calls = [];
  const api = async (path) => {
    calls.push(path);
    if (path.includes("/workflows/"))
      return {
        workflow_runs: [
          { id: 1, conclusion: "success" },
          { id: 2, conclusion: "cancelled" },
        ],
      };
    return { artifacts: [] };
  };
  assert.equal(await findBaseline(api, "feature/base", 123), null);
  assert.match(calls[0], /branch=feature%2Fbase/);
  assert.equal(calls.length, 2);
  assert.equal(await readArtifact(api, 1), null);
});
test("updates only the bot comment after rechecking the PR head", async () => {
  const run = { head_sha: "abc", head_branch: "feature", head_repository: { id: 7 } };
  const pull = { number: 3, state: "open", head: { sha: "abc", ref: "feature", repo: { id: 7 } } };
  const writes = [];
  const api = async (path, options) => {
    if (options) {
      writes.push([path, options]);
      return {};
    }
    if (path.startsWith("/issues/"))
      return [
        { id: 8, user: { login: "someone" }, body: COMMENT_MARKER },
        { id: 9, user: { login: "github-actions[bot]" }, body: COMMENT_MARKER },
      ];
    return pull;
  };
  assert.equal(await upsertConformanceComment(api, pull, run, "updated"), true);
  assert.deepEqual(writes, [["/issues/comments/9", { method: "PATCH", body: "updated" }]]);
  pull.head.sha = "def";
  assert.equal(await upsertConformanceComment(api, pull, run, "stale"), false);
  assert.equal(writes.length, 1);
});
test("reads a valid seven-suite artifact and finds its base-branch run", async () => {
  const definitions = [
    ["level1-pg", "blood-pg", 25],
    ["level1-sqlite", "blood-sqlite", 25],
    ["level2-pg", "blood-pg", 25],
    ["level2-sqlite", "blood-sqlite", 25],
    ["scenarios-pg", "blood-pg", 19],
    ["scenarios-sqlite", "blood-sqlite", 19],
    ["negative", "blood-negative", 200],
  ];
  const suites = definitions.map(([id, target, count]) => ({
    id,
    label: id,
    requested: count,
    completed: count,
    targets: [
      {
        target,
        suiteId: id,
        suiteLabel: id,
        requested: count,
        completed: count,
        passed: count,
        newFailed: 0,
        skipped: 0,
      },
    ],
  }));
  const artifact = zip(
    "conformance-report.json",
    JSON.stringify(buildConformanceReport({ mode: "smoke", elapsedMs: 1, suites })),
  );
  const api = async (path) => {
    if (path.includes("/workflows/"))
      return { workflow_runs: [{ id: 12, head_sha: "abcdef0", conclusion: "success" }] };
    if (path.includes("/runs/"))
      return { artifacts: [{ id: 3, name: "conformance-report", size_in_bytes: artifact.length }] };
    return artifact;
  };
  const baseline = await findBaseline(api, "feature/base", 42);
  assert.equal(baseline.headSha, "abcdef0");
  assert.equal(baseline.suites.length, 7);
});
