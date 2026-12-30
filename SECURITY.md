# Security policy

## Supported status

This repository is an experimental compiler prototype with no published package releases. Security fixes apply to the current `main` branch of `useverdict/verdict-blood`.

## Report a vulnerability

Submit a private report through [GitHub Security Advisories](https://github.com/useverdict/verdict-blood/security/advisories/new) or email [hey@useverdict.dev](mailto:hey@useverdict.dev).

Include enough detail to reproduce the issue safely:

- Minimal `.vd` policy, schema DDL, and operation input.
- Dialect (`postgres` or `sqlite`), Blood toolchain version, and database version.
- Expected authorization/query result versus observed SQL and result.

Maintainers will review the report privately and coordinate disclosure with you.
