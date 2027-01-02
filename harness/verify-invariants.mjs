import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { Prng } from "@useverdict/conformance";
import { parseProgram, validateProgramDeclarations } from "@useverdict/language";
import { diffPrograms, Z3Solver } from "@useverdict/verify";

const fd = `declare doc_org(Document, Organization);
@data_invariant("unique") unique_owner: assume a = b if doc_org(d,a) and doc_org(d,b);`;
const exclusive = `declare is_admin(User); declare is_contractor(User); declare guest(User);
@data_invariant assume not (is_contractor(u) and is_admin(u));`;
const access = `allow(u,"read",Document:d) if is_admin(u);
deny(u,"read",Document:d) if is_contractor(u);`;
const implication = `declare p(int); declare q(int); @data_invariant assume q(x) if p(x);`;
const tenant = `@table("docs",d:"text",o:"text") declare doc_org(Document, Organization); @context declare rls_tenant(Organization);
@data_invariant assume o = t if doc_org(d,o) and rls_tenant(t);
r(d) if doc_org(d,o) and rls_tenant(t) and o = t;`;
const cases = [
  [
    "keyed witness",
    '@table("docs", id:"text", org:"text") @primary_key("id") declare doc_org(Document, Organization); @data_invariant("unique") unique_owner: assume a = b if doc_org(d,a) and doc_org(d,b); r(d) if doc_org(d,a) and doc_org(d,b);',
    "self_join_elide",
  ],
  [
    "witness",
    fd + " declare doc(Document); r(d) if doc(d) and doc_org(d,a) and doc_org(d,b);",
    "self_join_elide",
  ],
  ["constant", fd + " r(a) if doc_org(d,a) and doc_org(d,Organization:one);", "egd_unify"],
  [
    "conflict",
    fd + " r(d) if doc_org(d,Organization:one) and doc_org(d,Organization:two);",
    "branch_cull",
  ],
  ["denial", exclusive + " r(u) if is_admin(u) and is_contractor(u);", "branch_cull"],
  ["direct", exclusive + access, "deny_prune"],
  [
    "helper",
    exclusive + " staff(u) if is_admin(u); " + access.replace("is_admin", "staff"),
    "deny_prune",
  ],
  ["partial", exclusive + access + ' allow(u,"read",Document:d) if guest(u);'],
  [
    "mapped allow",
    exclusive +
      access +
      ' @table("grants",u:"text",a:"text",d:"text") declare allow(User,string,Document);',
  ],
  [
    "mapped deny",
    exclusive +
      access +
      ' @table("blocks",u:"text",a:"text",d:"text") declare deny(User,string,Document);',
  ],
  ["sequential", implication + " r(x) if p(x) and q(x);", "tgd_elide"],
  [
    "cycle",
    implication + " @data_invariant assume p(x) if q(x); r(x) if p(x) and q(x);",
    "tgd_elide",
  ],
  ["union", implication + " r(x) if p(x); r(x) if q(x);", "union_subsume"],
  ["wildcard", implication + " r(_:int) if p(x); r(1) if q(x);"],
  ["present", tenant, "context_elide"],
  ["absent", tenant],
  ["mode present", tenant, "context_elide"],
  ["mode absent", tenant],
  [
    "chase",
    `declare p(int,int); declare q(int); declare blocked(int);
@data_invariant assume a = b if p(x,a) and p(x,b);
@data_invariant assume q(a) if p(x,a);
@data_invariant assume not (q(a) and blocked(a));
r(x) if p(x,a) and p(x,b) and blocked(b); r(x) if p(x,a) and p(x,b);`,
    "branch_cull",
  ],
];

function randomPolicy(seed) {
  const rng = new Prng(seed);
  const rules = ["declare p(int,int); declare q(int); declare s(int);"];
  if (seed === 1) rules.push("declare tri(int,int,int);");
  for (const assumption of rng
    .shuffle([
      "a = b if p(x,a) and p(x,b)",
      "q(x) if p(x,a)",
      "s(x) if q(x)",
      "not (s(x) and p(x,a))",
      "a = 1 if p(x,a)",
    ])
    .slice(0, rng.int(1, 5)))
    rules.push("@data_invariant assume " + assumption + ";");
  const atoms = ["p(x,a)", "p(x,b)", "p(x,1)", "q(x)", "s(x)"];
  for (const head of ["h", "r", "r"]) {
    const body = rng.sampleDistinct(head === "h" ? atoms : [...atoms, "h(x)"], rng.int(1, 4));
    rules.push(head + "(x) if " + body.join(" and ") + ";");
  }
  if (seed === 1) rules.push("triple(x) if tri(x,1,b) and b != 1 and not q(x);");
  return rules.join("\n");
}

function parse(source) {
  const parsed = parseProgram(source.replace(/\b[a-z]\w*:\s*(?=assume\s)/g, ""));
  if (!parsed.ok) throw parsed.error;
  const errors = validateProgramDeclarations(parsed.program);
  assert.equal(errors.length, 0, JSON.stringify(errors));
  return parsed.program;
}

export async function verifyInvariants({ compilerPath, dialect }) {
  const solver = new Z3Solver();
  const counts = {};
  let predicates = 0,
    mutations = 0;
  try {
    for (const [name, policy, expected] of [
      ...cases,
      ...Array.from({ length: 25 }, (_, i) => ["seed " + (i + 1), randomPolicy(i + 1)]),
    ]) {
      const auth = policy.includes("allow(");
      const mapped = policy.replace(
        /(^|(?<=;)\s*)declare (\w+)\(([^)]+)\);/g,
        (_, prefix, name, types) =>
          prefix +
          `@table("${name}",${types
            .split(",")
            .map(
              (t, i) =>
                `c${i}:"${t === "int" ? (dialect === "pg" ? "bigint" : "integer") : "text"}"`,
            )
            .join(",")}) declare ${name}(${types});`,
      );
      const source = `@database("${dialect === "pg" ? "postgres" : "sqlite"}") @profile("${auth ? "authorization" : "general"}")\n${mapped}`;
      const contextFacts =
        name === "present"
          ? [
              {
                predicate: "rls_tenant",
                terms: [{ kind: "identity", entityType: "Organization", id: "ctx_witness" }],
              },
            ]
          : [];
      const mode = name.startsWith("mode ") ? name.slice(5) : undefined;
      const requests = [
        { id: "load", op: "load", sessionId: "s", policyVd: source },
        {
          id: "inspect",
          op: "inspectOptimized",
          sessionId: "s",
          contextFacts,
          contextModes: mode && { rls_tenant: mode },
        },
        { id: "describe", op: "describe", sessionId: "s" },
      ];
      const child = spawnSync(compilerPath, ["--compile-stdio"], {
        input: requests.map((r) => JSON.stringify(r) + "\n").join(""),
        encoding: "utf8",
      });
      assert.equal(child.status, 0, child.stderr);
      const responses = child.stdout.trim().split("\n").map(JSON.parse);
      assert.deepEqual(
        responses.map((r) => r.id),
        ["load", "inspect", "describe"],
      );
      for (const response of responses)
        assert.ok(response.ok, name + " " + JSON.stringify(response));
      const { optimizedVd, optimizations } = responses[1];
      for (const event of optimizations) {
        const declaration = responses[2].dataInvariants.find(
          (item) => item.id === event.assumption.id,
        );
        assert.ok(declaration, name);
        const metadata = { ...declaration };
        delete metadata.predicates;
        delete metadata.contextPredicates;
        assert.deepEqual(event.assumption, metadata, name);
        assert.equal(event.rationale, metadata.rationale ?? "");
      }
      if (name === "keyed witness") assert.ok(optimizedVd.includes('@primary_key("id")'));
      const kinds = optimizations.map((e) => e.kind);
      for (const kind of kinds) counts[kind] = (counts[kind] ?? 0) + 1;
      if (expected) assert.ok(kinds.includes(expected), name + " " + optimizedVd + " " + kinds);
      if (name === "mapped deny" || name === "mapped allow")
        assert.ok(optimizedVd.includes("declare " + name.split(" ")[1] + "("));
      if (auth && !expected && name !== "mapped deny")
        assert.ok(!kinds.includes("deny_prune"), name);
      if (name === "wildcard") assert.ok(!kinds.includes("union_subsume"));
      if (name === "witness") assert.equal(optimizedVd.match(/doc_org\(/g).length, 2);
      if (name === "absent" || name === "present") {
        assert.equal(optimizedVd.match(/rls_tenant\(/g).length, name === "present" ? 1 : 2);
        if (name === "absent") assert.deepEqual(kinds, []);
      }
      if (mode) {
        assert.equal(optimizedVd.includes("@context declare rls_tenant"), mode === "present");
        if (mode === "absent") assert.deepEqual(kinds, []);
      }
      const assumption =
        (mode ?? name) === "present"
          ? "assume rls_tenant(Organization:ctx_witness);"
          : (mode ?? name) === "absent"
            ? "assume not rls_tenant(t: Organization);"
            : "";

      const original = parse(
        source.replace(/@data_invariant(?:\("[^"]*"\))?/g, "") + "\n" + assumption,
      );
      assert.equal(
        original.assumptions.length,
        policy.match(/@data_invariant/g).length + Number(Boolean(assumption)),
        name,
      );
      const report = await diffPrograms(original, parse(optimizedVd), { solver });
      assert.ok(
        report.equivalent &&
          report.predicates.length > 0 &&
          report.predicates.every(
            (p) => p.widened.status === "equivalent" && p.narrowed.status === "equivalent",
          ),
        name + " " + optimizedVd + " " + JSON.stringify(report),
      );
      predicates += report.predicates.length;
      if (name === "partial" || name === "witness") {
        const changed =
          name === "witness"
            ? optimizedVd.replace(/^r\(.*$/m, "r(d) if doc(d);")
            : optimizedVd.replace(/^deny\(.*$/m, "");
        assert.notEqual(changed, optimizedVd);
        const result = await diffPrograms(original, parse(changed), { solver });
        assert.equal(result.status, "different", name + " " + JSON.stringify(result));
        assert.ok(
          result.predicates.some((p) => p.widened.counterexample || p.narrowed.counterexample),
          name,
        );
        mutations++;
      }
    }
    const mutants = [
      [
        "tgd witness",
        "declare p(int); declare q(int); assume q(x) if p(x); r(x) if q(x);",
        "declare p(int); declare q(int); assume q(x) if p(x); r(x) if p(x);",
      ],
      [
        "union arm",
        "declare p(int); declare q(int); r(x) if p(x); r(x) if q(x);",
        "declare p(int); declare q(int); r(x) if p(x);",
      ],
      [
        "wrong substitution",
        "declare p(int,int); assume a = b if p(x,a) and p(x,b); r(x,a) if p(x,a);",
        "declare p(int,int); assume a = b if p(x,a) and p(x,b); r(x,x) if p(x,a);",
      ],
    ];
    for (const [name, source, mutant] of mutants) {
      const result = await diffPrograms(
        parse('@profile("general") ' + source),
        parse('@profile("general") ' + mutant),
        { solver },
      );
      assert.equal(result.status, "different", name + " " + JSON.stringify(result));
      assert.ok(
        result.predicates.some((p) => p.widened.counterexample || p.narrowed.counterexample),
        name,
      );
      mutations++;
    }
  } finally {
    await solver.close();
  }
  for (const kind of [
    "egd_unify",
    "self_join_elide",
    "branch_cull",
    "deny_prune",
    "union_subsume",
    "context_elide",
    "tgd_elide",
  ])
    assert.ok(counts[kind], kind);
  assert.equal(mutations, 5);
  return { handcrafted: cases.length, seeds: 25, predicates, mutations, optimizations: counts };
}
