# Contributing to Verdict for Blood

This repository is an experimental Verdict SQL compiler written in [Blood](https://blood-lang.org/). We are not actively seeking external pull requests right now, but we welcome bug reports, SQL-plan feedback, and discussion.

For feedback or contribution ideas, email [hey@useverdict.dev](mailto:hey@useverdict.dev). Please get in touch before starting work or opening a pull request so we can align on scope.

## Prerequisites

- Blood `0.0.26` with Clang 16+ (`clang`, `lld`)
- Node.js 24+ and pnpm 12+ (for the `@useverdict/conformance` test harness)
- PostgreSQL 18 (optional, for live PostgreSQL conformance and fan-out runs)

Before submitting changes, verify:

```sh
blood test && blood check && blood lint && blood build verdict.stdio.main --dev -o bin/verdict-stdio
pnpm --dir harness install --node-linker=hoisted
pnpm --dir harness test
node harness/score.mjs --suite snapshots --dialect pg --skip-build
node harness/score.mjs --suite snapshots --dialect sqlite --skip-build
```

Accepted contributions are licensed under the project's [Apache-2.0 license](LICENSE) (see Section 5, Submission of Contributions).
