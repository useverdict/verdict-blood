import {
  BundleWorker,
  campaignBundle,
  campaignLevel2Bundle,
  renderPolicyVd,
} from "@useverdict/conformance";
import { evaluateBundle, verifyProofWitness } from "@useverdict/oracle";
import { actualRows } from "./quality.mjs";

const user = (id) => ({ kind: "identity", entityType: "User", id });
const atom = (predicate, ...terms) => ({ kind: "atom", predicate, terms });
const variable = (name) => ({ kind: "var", name, typeName: "User" });
const x = variable("x"),
  y = variable("y"),
  z = variable("z");
const read = { kind: "string", value: "read" };
const rule = (id, head, ...items) => ({
  id,
  head,
  body: items.length === 1 ? items[0] : { kind: "and", items },
});

export function proveFixtures(dialect) {
  return ["diamond", "cycle", "cycle96", "mutual"].map((workload) => fixture(dialect, workload));
}

function fixture(dialect, workload) {
  const declarations = {
    entities: ["User"],
    globals: [],
    tables: [],
    predicates: ["edge", "share", "reach", "lineage"].map((name) => ({
      name,
      argTypes: ["User", "User"],
      kind: ["edge", "share"].includes(name) ? "fact" : "derived",
    })),
  };
  declarations.predicates.push({ name: "origin", argTypes: ["User"], kind: "fact" });
  const rules = {
    helpers: [
      rule("base", atom("reach", x, y), atom("origin", x), atom("edge", x, y)),
      rule("step", atom("reach", x, z), atom("reach", x, y), atom("edge", y, z)),
      rule("direct", atom("lineage", x, z), atom("share", x, z)),
      rule("inherited", atom("lineage", x, z), atom("reach", x, y), atom("share", y, z)),
    ],
    allows: [
      rule("grant", atom("allow", x, { kind: "const", value: read }, z), atom("lineage", x, z)),
    ],
    denies: [
      rule("block", atom("deny", x, { kind: "const", value: read }, z), atom("reach", x, z)),
    ],
  };
  const groundFacts = ["start", "c0"].map((id) => ({ predicate: "origin", terms: [user(id)] }));
  const edge = (a, b) => groundFacts.push({ predicate: "edge", terms: [user(a), user(b)] });
  let layer = ["start"];
  for (let i = 0; i < 12; i++) {
    const next = [i + "a", i + "b"];
    for (const a of layer) for (const b of next) edge(a, b);
    layer = next;
  }
  for (const a of layer) edge(a, "end");
  const size = workload === "cycle96" ? 96 : 16;
  for (let i = 0; i < size; i++) edge("c" + i, "c" + (i + 1));
  edge("c" + size, "c3");
  if (workload.startsWith("cycle")) for (let i = 0; i < 1024; i++) edge("other", "leaf" + i);
  for (const [a, b] of [
    ["end", "doc"],
    ["start", "end"],
    ["start", "direct"],
  ])
    groundFacts.push({ predicate: "share", terms: [user(a), user(b)] });
  const prove = (id, predicate, a, b) => ({
    id,
    kind: "prove",
    predicate,
    terms: [user(a), user(b)],
  });
  const operations = [
    prove("diamond", "reach", "start", "end"),
    prove("miss", "reach", "start", "absent"),
    prove("cycle", "reach", "c0", "c16"),
    prove("cycle96", "reach", "c0", "c96"),
    prove("lineage", "lineage", "start", "doc"),
    prove("direct", "lineage", "start", "direct"),
    {
      id: "denied",
      kind: "prove",
      predicate: "authorize",
      terms: [user("start"), read, user("end")],
    },
  ];
  if (workload === "mutual") {
    declarations.predicates.push({ name: "mirror", argTypes: ["User", "User"], kind: "derived" });
    rules.helpers.push(
      rule("copy", atom("mirror", x, y), atom("reach", x, y)),
      rule("back", atom("reach", x, y), atom("mirror", x, y)),
    );
    operations.push(prove("mutual", "mirror", "start", "end"));
  }
  const bundle = {
    version: 1,
    seed: "prove-fanout",
    level: "deductive",
    capabilities: ["core-deductive"],
    declarations,
    rules,
    groundFacts,
    physicalTables: [],
    requests: [
      {
        id: "bench",
        contextFacts: [],
        runtimeBindings: {},
        operations: operations.filter((op) =>
          workload === "diamond" ? !op.id.startsWith("cycle") : op.id === workload,
        ),
      },
    ],
  };
  bundle.renderedPolicyVd =
    '@database("' + (dialect === "pg" ? "postgres" : "sqlite") + '")\n' + renderPolicyVd(bundle);
  return bundle;
}

export async function runProve({ compilerPath, postgresUrl, dialect, seeds }) {
  const worker = new BundleWorker(process.execPath, [
    new URL("./worker.mjs", import.meta.url).pathname,
    "--stdio",
    "--dialect",
    dialect,
    "--compiler",
    compilerPath,
    "--benchmark-proofs",
    ...(postgresUrl ? ["--postgres-url", postgresUrl] : []),
  ]);
  const cases = [];
  let fuzz = 0;
  async function check(bundle, benchmark) {
    for (const request of bundle.requests)
      request.operations = request.operations.filter((op) => op.kind === "prove");
    const results = await worker.evaluate(bundle).catch((error) => {
      throw Error(bundle.seed + " " + error.message, { cause: error });
    });
    for (const [i, request] of bundle.requests.entries())
      for (const [j, goal] of request.operations.entries()) {
        const { result, telemetry } = results[i].operations[j];
        let valid;
        if (goal.predicate === "authorize") {
          const [actor, action, resource] = goal.terms;
          const auth = { id: goal.id, kind: "authorize", actor, action: action.value, resource };
          const decision = evaluateBundle({
            ...bundle,
            requests: [{ ...request, operations: [auth] }],
          })[0].operations[0].result;
          valid =
            !decision.value &&
            result.kind === "proof" &&
            !result.value &&
            result.steps.length === 0;
        } else valid = verifyProofWitness(bundle, request, goal, result);
        if (!valid)
          throw Error(
            "Invalid witness " +
              bundle.seed +
              "/" +
              goal.id +
              " " +
              JSON.stringify(result).slice(0, 300),
          );
        if (!benchmark) {
          fuzz++;
          continue;
        }
        if (goal.id === "cycle96" && result.steps.length !== 193)
          throw Error("Expected 96 edges and 96 reach facts plus origin");
        const { explain, sql, executionMs, wireRows, wireBytes } = telemetry;
        const plan = explain[0];
        if (goal.id === "diamond" && dialect === "pg" && actualRows(plan.Plan) > 5000)
          throw Error("Diamond exceeded the 5000-row plan budget");
        cases.push({
          name: goal.id,
          steps: result.steps.length,
          wireRows,
          wireBytes,
          bytes: Buffer.byteLength(sql[0]),
          ms: executionMs,
          ...(dialect === "pg"
            ? { actualRows: actualRows(plan.Plan), executionMs: plan["Execution Time"] }
            : { plan: explain.map((row) => row.detail) }),
        });
      }
  }
  try {
    for (const bundle of proveFixtures(dialect)) await check(bundle, true);

    for (let i = 0; i < seeds; i++) {
      const seed = String(i + 1);
      await check(campaignBundle(seed, i % 2 === 1, true), false);
      await check(campaignLevel2Bundle(seed, dialect, true), false);
    }
  } finally {
    await worker.close();
  }
  return { dialect, cases, fuzz };
}
