import assert from "node:assert/strict";
import { parseProgram } from "@useverdict/language";
import { forwardCase, forwardShowcases } from "./invariants.mjs";
import { campaignBundle, campaignLevel2Bundle, renderPolicyVd } from "@useverdict/conformance";
import {
  evaluateBundle,
  projectTables,
  verifyProofWitness,
  canonicalizeGroundValue,
} from "@useverdict/oracle";

const key = (tuple) => JSON.stringify(tuple.map(canonicalizeGroundValue));
const literal = (v) =>
  v.kind === "identity"
    ? v.entityType + ":" + JSON.stringify(v.id)
    : v.kind === "int"
      ? v.value
      : JSON.stringify(v.value);

function dependency(rows) {
  const values = new Map();
  for (const [x, y] of rows) {
    const k = key([x]),
      v = key([y]);
    if (values.has(k) && values.get(k) !== v) return null;
    values.set(k, v);
  }
  return values;
}

export function mine(bundle) {
  const facts = bundle.level === "deductive" ? bundle.groundFacts : projectTables(bundle);
  const relations = bundle.declarations.predicates
    .filter((p) => p.kind === "fact")
    .map((p) => ({
      ...p,
      rows: facts.filter((f) => f.predicate === p.name).map((f) => f.terms),
    }));
  const assumptions = [];
  function add(axiom, p, other, second = "y") {
    assumptions.push("@data_invariant assume " + axiom + ";");
    const predicate = "invariant_probe_" + (assumptions.length - 1);
    const terms = p.argTypes.map((typeName, i) => ({ kind: "var", name: i ? "y" : "x", typeName }));
    const first = { kind: "atom", predicate: p.name, terms };
    const body = other
      ? {
          kind: "and",
          items: [
            first,
            {
              kind: "atom",
              predicate: other.name,
              terms: terms.map((v, i) => (i ? { ...v, name: second } : v)),
            },
          ],
        }
      : first;
    bundle.declarations.predicates.push({ name: predicate, kind: "derived", argTypes: p.argTypes });
    bundle.rules.helpers.push({ id: predicate, head: { predicate, terms }, body });
    for (const request of bundle.requests)
      request.operations.push({
        id: predicate,
        kind: "query",
        predicate,
        args: terms.map((t) => ({ free: t.name })),
      });
  }
  for (const p of relations) {
    const arity = p.argTypes.length;
    if (arity !== 1 && arity !== 2) continue;
    const atom = p.name + (arity === 1 ? "(x)" : "(x,y)");
    if (p.acceptContext) {
      // Include mapped rows in every active request, but never combine
      // context facts from different requests into one logical relation.
      const active = bundle.requests
        .map((r) => r.contextFacts.filter((f) => f.predicate === p.name).map((f) => f.terms))
        .filter((rows) => rows.length)
        .map((rows) => [...p.rows, ...rows]);
      if (arity === 2 && active.length && active.every(dependency))
        add("y = z if " + atom + " and " + p.name + "(x,z)", p, p, "z");
      continue;
    }
    if (!p.rows.length) continue;
    const values = arity === 2 ? dependency(p.rows) : null;
    if (values) add("y = z if " + atom + " and " + p.name + "(x,z)", p, p, "z");
    for (const [i, v] of p.rows[0].entries()) {
      if (v.kind !== "timestamptz" && p.rows.every((row) => key([row[i]]) === key([v])))
        add((i ? "y" : "x") + " = " + literal(v) + " if " + atom, p);
    }
    for (const q of relations) {
      if (q === p || JSON.stringify(p.argTypes) !== JSON.stringify(q.argTypes)) continue;
      const other = q.name + (arity === 1 ? "(x)" : "(x,y)");
      if (q.acceptContext) {
        if (!values) continue;
        const active = bundle.requests.filter((r) =>
          r.contextFacts.some((f) => f.predicate === q.name),
        );
        if (
          active.length &&
          active.every((r) =>
            [
              ...q.rows,
              ...r.contextFacts.filter((f) => f.predicate === q.name).map((f) => f.terms),
            ].every(([x, y]) => !values.has(key([x])) || values.get(key([x])) === key([y])),
          )
        )
          add("y = z if " + atom + " and " + q.name + "(x,z)", p, q, "z");
        continue;
      }
      const right = new Set(q.rows.map(key));
      if (p.rows.every((row) => right.has(key(row)))) add(other + " if " + atom, p, q);
      if ((p.name < q.name || !q.rows.length) && p.rows.every((row) => !right.has(key(row))))
        add("not (" + atom + " and " + other + ")", p, q);
    }
  }
  bundle.renderedPolicyVd = renderPolicyVd(bundle);
  return assumptions;
}

// Check the public source identity independently of optimizer event indices.
function declaration(source, index) {
  const [, rationale, label, rule] = source.match(
    /^@data_invariant(?:\((".*")\))?\s+(?:([a-z]\w*):\s*)?(assume .+);$/,
  );
  const parsed = parseProgram(rule + ";");
  assert.ok(parsed.ok, rule);
  const { constraint, body } = parsed.program.assumptions[0];
  function render(node) {
    if (node.kind === "predicate") return node.name + "(" + node.args.map(render).join(", ") + ")";
    if (node.kind === "comparison")
      return render(node.left) + (node.operator === "eq" ? " = " : " != ") + render(node.right);
    if (node.kind === "identity")
      return (
        node.typeName +
        ":" +
        (/^(?:[a-zA-Z_]\w*|-?\d+)$/.test(node.id) ? node.id : JSON.stringify(node.id))
      );
    if (node.kind === "not") {
      const value = render(node.operand);
      return "not " + (node.operand.kind === "and" ? "(" + value + ")" : value);
    }
    if (node.operands) return node.operands.map(render).join(" " + node.kind + " ");
    return rule.slice(node.span.start, node.span.end);
  }
  const text = rationale && JSON.parse(rationale);
  const metadata = {
    id: label ?? "#assume_" + (index + 1),
    ...(label && { label }),
    rule: "assume " + render(constraint) + (body ? " if " + render(body) : ""),
    ...(text && { rationale: text }),
  };
  return { metadata, constraint, body };
}

function resolve(term, env, globals) {
  switch (term.kind) {
    case "var":
    case "variable":
      return env.get(term.name);
    case "global":
      return globals[term.name];
    case "const":
      return term.value;
    case "identity":
      return { kind: "identity", entityType: term.typeName, id: term.id };
    case "integer":
      return { kind: "int", value: String(term.value) };
    case "boolean":
      return { kind: "bool", value: term.value };
    case "string":
      return { kind: "string", value: term.value };
  }
}

function match(terms, tuple, env, globals) {
  if (terms.length !== tuple.length) return;
  const next = new Map(env);
  for (const [i, term] of terms.entries()) {
    if (term.kind === "wildcard") continue;
    const value = tuple[i];
    if (term.kind === "var" || term.kind === "variable") {
      if (next.has(term.name) && key([next.get(term.name)]) !== key([value])) return;
      next.set(term.name, value);
    } else {
      const expected = resolve(term, next, globals);
      if (!expected || key([expected]) !== key([value])) return;
    }
  }
  return next;
}

function solve(body, known, env, globals) {
  if (body.kind === "and")
    return (body.items ?? body.operands).reduce(
      (states, item) => states.flatMap((state) => solve(item, known, state, globals)),
      [env],
    );
  if (body.kind === "or")
    return (body.items ?? body.operands).flatMap((item) => solve(item, known, env, globals));
  if (body.kind === "comparison") {
    const left = resolve(body.left, env, globals);
    const right = resolve(body.right, env, globals);
    if (left && right)
      return (key([left]) === key([right])) === (body.operator === "eq") ? [env] : [];
    if (body.operator === "eq" && (left || right))
      return [new Map(env).set((left ? body.right : body.left).name, left ?? right)];
    return [];
  }
  if (!["atom", "predicate"].includes(body.kind)) return [];
  return known
    .filter((f) => f.predicate === (body.name ?? body.predicate))
    .map((f) => match(body.args ?? body.terms, f.terms, env, globals))
    .filter(Boolean);
}

function entails(axiom, step, known, context) {
  const { constraint, body } = axiom;
  if (constraint.kind === "predicate" && constraint.name === step.predicate) {
    const env = match(constraint.args, step.terms, new Map(), {});
    return env && solve(body, known, env, {}).length > 0;
  }
  if (
    constraint.kind !== "comparison" ||
    constraint.operator !== "eq" ||
    step.terms.length !== 1 ||
    !context.some((f) => f.predicate === step.predicate)
  )
    return false;
  // A nonempty context supplies an arbitrary member. The equality must
  // force its value from a previously established premise.
  for (const [member, other] of [
    [constraint.left, constraint.right],
    [constraint.right, constraint.left],
  ]) {
    const items = body.operands ?? [body];
    const index = items.findIndex(
      (a) => a.name === step.predicate && a.args[0].name === member.name,
    );
    if (index < 0) continue;
    const rest = { kind: "and", operands: items.filter((_, i) => i !== index) };
    if (
      solve(rest, known, new Map(), {}).some(
        (env) => env.has(other.name) && key([env.get(other.name)]) === key(step.terms),
      )
    )
      return true;
  }
  return false;
}

export function verifyInvariantProof(bundle, request, op, witness, assumptions, telemetry) {
  assert.equal(witness.kind, "proof");
  const cited = new Map();
  const declarations = assumptions.map(declaration);
  const contexts = new Set(
    bundle.declarations.predicates.filter((p) => p.acceptContext).map((p) => p.name),
  );
  function active(node) {
    if (!node) return true;
    if (node.kind === "predicate" && contexts.has(node.name))
      return request.contextFacts.some((f) => f.predicate === node.name);
    if (node.kind === "not") return active(node.operand);
    if (node.kind === "or") return node.operands.some(active);
    return !node.operands || node.operands.every(active);
  }
  if ("assumptions" in witness) assert.ok(witness.value && witness.assumptions.length);
  for (const item of witness.assumptions ?? []) {
    const index = declarations.findIndex((a) => a.metadata.id === item.id);
    assert.ok(index >= 0 && !cited.has(item.id), item.id);
    assert.deepEqual(item, declarations[index].metadata);
    const { constraint, body } = declarations[index];
    assert.ok(active(constraint) && active(body), item.id);
    // Optimizer indices refer to expanded branches, not source statements.
    assert.ok(
      telemetry.optimizations.some((event) => event.assumption.id === item.id),
      item.id,
    );
    cited.set(item.id, declarations[index]);
  }
  if (!witness.value) assert.deepEqual(witness.steps, []);
  const base = bundle.level === "deductive" ? bundle.groundFacts : projectTables(bundle);
  const initial = [...base, ...request.contextFacts];
  const rules = [...bundle.rules.helpers, ...bundle.rules.allows];
  const known = [];
  for (const step of witness.steps) {
    const same = (f) => f.predicate === step.predicate && key(f.terms) === key(step.terms);
    assert.ok(!known.some(same), "duplicate proof step");
    if ("assumedBy" in step) {
      const axiom = cited.get(step.assumedBy);
      assert.ok(axiom && entails(axiom, step, known, request.contextFacts), JSON.stringify(step));
    } else {
      assert.ok(
        initial.some(same) ||
          rules.some(({ head, body }) => {
            if (head.predicate !== step.predicate || !body) return false;
            const env = match(head.terms, step.terms, new Map(), request.runtimeBindings);
            return env && solve(body, known, env, request.runtimeBindings).length;
          }) ||
          (step.predicate === "authorize" &&
            known.some((f) => f.predicate === "allow" && key(f.terms) === key(step.terms))),
        JSON.stringify(step),
      );
    }
    known.push(step);
  }
  if (known.length)
    assert.ok(known.some((f) => f.predicate === op.predicate && key(f.terms) === key(op.terms)));
}

export async function compare(worker, bundle, assumptions) {
  // The oracle accepts the conformance wire names. Only the compiler uses
  // the newer operation names.
  const expected = evaluateBundle({
    ...bundle,
    requests: bundle.requests.map((request) => ({
      ...request,
      operations: request.operations.map((op) => ({
        ...op,
        kind:
          { "sql.isAuthorized": "sql.exists", "sql.authorizedIds": "sql.enumerate" }[op.kind] ??
          op.kind,
      })),
    })),
  });
  const plain = await worker.evaluate(bundle);
  const active = await worker.evaluate({
    ...bundle,
    renderedPolicyVd: bundle.renderedPolicyVd + "\n" + assumptions.join("\n"),
  });
  for (const actual of [plain, active]) {
    assert.deepEqual(
      actual.map((r) => r.id),
      expected.map((r) => r.id),
      bundle.seed,
    );
    for (const [i, r] of actual.entries())
      assert.equal(r.operations.length, expected[i].operations.length, bundle.seed);
  }
  for (const [i, request] of bundle.requests.entries()) {
    for (const [j, op] of request.operations.entries()) {
      const label = bundle.seed + "/" + request.id + "/" + op.id;
      const base = plain[i].operations[j],
        optimized = active[i].operations[j];
      assert.equal(base.id, op.id, label);
      assert.equal(optimized.id, op.id, label);
      if (op.kind === "prove") {
        assert.equal(optimized.result.value, base.result.value, label);
        verifyInvariantProof(
          bundle,
          request,
          op,
          optimized.result,
          assumptions,
          optimized.telemetry,
        );
      } else assert.deepEqual(optimized.result, base.result, label + " optimized vs baseline");
      for (const entry of [base, optimized]) {
        let result = entry.result;
        if (op.kind === "prove") {
          if (entry === base || !result.assumptions)
            assert.ok(verifyProofWitness(bundle, request, op, result), label + " invalid proof");
          result = { kind: "boolean", value: result.value };
        }
        assert.deepEqual(result, expected[i].operations[j].result, label + " vs oracle");
      }
    }
  }
  return { plain, active };
}

export async function fuzzInvariants(worker, dialect, seeds) {
  const operations = {},
    optimizations = {},
    rewrittenByOp = {},
    rewrittenByKind = {};
  let mined = 0,
    originalChangedOps = 0,
    probeChangedOps = 0,
    policyOptimizationEvents = 0;
  for (let i = 1; i <= seeds; i++) {
    for (const [bundle, supplied] of [
      [campaignBundle("level1-" + i, false, true)],
      [campaignLevel2Bundle("level2-" + i, dialect, true)],
      forwardCase(dialect, i),
      ...(i === 1 ? forwardShowcases(dialect) : []),
    ]) {
      try {
        const originalCounts = bundle.requests.map((r) => r.operations.length);
        const assumptions = supplied ?? mine(bundle);
        mined += assumptions.length;
        const { plain, active } = await compare(worker, bundle, assumptions);
        for (const [i, request] of bundle.requests.entries()) {
          for (const [j, op] of request.operations.entries()) {
            const before = plain[i].operations[j].telemetry;
            const after = active[i].operations[j].telemetry;
            const original = j < originalCounts[i];
            const kind =
              { "sql.exists": "sql.isAuthorized", "sql.enumerate": "sql.authorizedIds" }[op.kind] ??
              op.kind;
            if (original) operations[kind] = (operations[kind] ?? 0) + 1;
            if (before.compiledSql !== after.compiledSql) {
              if (original) {
                originalChangedOps++;
                rewrittenByOp[kind] = (rewrittenByOp[kind] ?? 0) + 1;
                for (const kind of new Set(after.optimizations.map((event) => event.kind)))
                  rewrittenByKind[kind] = (rewrittenByKind[kind] ?? 0) + 1;
              } else probeChangedOps++;
            }
            for (const event of after.optimizations) {
              policyOptimizationEvents++;
              optimizations[event.kind] = (optimizations[event.kind] ?? 0) + 1;
            }
          }
        }
      } catch (error) {
        throw Error(bundle.seed + " " + error.stack, { cause: error });
      }
    }
  }
  assert.ok(originalChangedOps > 0, "No original operation changed SQL or switched plan type");
  for (const kind of [
    "authorize",
    "enumerate",
    "filter",
    "query",
    "sql.isAuthorized",
    "sql.authorizedIds",
    "prove",
  ])
    assert.ok(operations[kind], kind);
  return {
    seeds,
    bundles: seeds * 3 + 5,
    mined,
    operations,
    originalChangedOps,
    probeChangedOps,
    policyOptimizationEvents,
    optimizations,
    rewrittenByOp,
    rewrittenByKind,
  };
}
