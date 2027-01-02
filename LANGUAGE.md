# Verdict Language (`.vd`) Reference

Concise, self-contained contract for Verdict (`.vd`) programs accepted by the Verdict SQL compiler.

## 1. Lexical Rules

- **Line comments:** `// ...` to end of line. (No `/* */` block comments.)
- **Semicolons:** Statements conventionally end with `;` (the parser accepts adjacent statements without trailing semicolons where unambiguous).
- **Identifiers:**
  - Predicates, variables, statement labels: `[a-z][a-zA-Z0-9_]*` (lowercase initial, typically `snake_case`).
  - Entity types: `[A-Z][a-zA-Z0-9_]*` (`PascalCase`), excluding reserved primitive spellings.
- **Reserved keywords:** `if`, `and`, `or`, `not`, `true`, `false`.
- **Contextual keywords:** `declare`, `const`, `let`, `test`, `verify`, `assert`, `commit`, `delete`, `query`, `assume`, `equals`, `contains`, `null`. These words can name predicates when followed by `(` and labels when followed by `:`.
- **Reserved type spellings (rejected as entity types or aliases):**
  - Canonical primitive types: `int`, `string`, `boolean`, `timestamptz`.
  - Rejected aliases/entity names: `Int`, `Integer`, `integer`, `Number`, `number`, `String`, `Boolean`, `Bool`, `bool`.

## 2. Terms, Literals, and Values

| Category | Syntax | Notes |
| --- | --- | --- |
| **Typed identity** | `User:alice`, `Document:123`, `User:"alice@example.com"` | Pairs `PascalCase` entity type with string ID. Unquoted IDs allow identifier or integer tokens (including negative ints); quoted IDs use string escaping. `User:123`, `123`, and `"123"` are distinct. |
| **String** | `"read"`, `"a\"b\\c"` | Double-quoted; supports `\"`, `\\`, `\n`, `\r`, and `\t`. Use `\uXXXX` for a UTF-16 code unit with four hexadecimal digits. Surrogates must form a pair. Escape all control characters below U+0020. |
| **Integer** | `0`, `42`, `-9223372036854775808` | Signed 64-bit integer (`i64`). No floating-point literals. |
| **Boolean** | `true`, `false` | Distinct from `1`/`0` and `"true"`/`"false"`. |
| **Timestamp** | `"2026-01-01T00:00:00Z"` (in `timestamptz` context) | UTC RFC 3339 timestamp with microsecond precision. |
| **Variable** | `u`, `user: User`, `n: int`, `s: string`, `b: boolean`, `t: timestamptz` | Optional type qualifier constrains matches without coercing values. Qualifiers for the same variable must agree within a scope. |
| **Wildcard** | `_`, `_: Document`, `_: int` | Whole predicate argument only. Each `_` matches independently; on mapped tables, requires a non-NULL column value. |
| **Runtime variable** | `$now`, `$tenant_id` | Declared via `declare $name: type;` or `const $name = value;`. Outside rule unification. |

## 3. File Directives

Place each directive at root scope at most once. A trailing `;` is optional after `@database` and `@profile`.

- `@database("postgres")` or `@database("sqlite")` — selects target SQL dialect. Required at root scope and matched against the host's requested dialect in `mapped` host mode; rejected in `managed` host mode unless the host sets `ignoreDatabaseDirectives` to `true`; accepted without physical validation in `test` host mode; optional in legacy mode.
- `@profile("authorization")` or `@profile("general")` — selects validation and execution profile (mismatch with host profile is a validation error `profile-mismatch`).
- `// @verdict:validate negation=fact_only|unrestricted strict_arity=warn|off mode=program|script` — optional comment directive; each option key may appear at most once.

## 4. Declarations, Constants, and Database Mapping

### Predicates and Arity
- Every predicate has arity **1, 2, or 3**. Same name with different arity identifies a distinct predicate (`member/2` vs `member/3`).

### Runtime variables and compile-time constants
```verdict
declare $now: int;
declare $tenant_id: Tenant;
const $min_level = 3;
const $excluded = "private";
```
- `declare $name: type;` declares a request-time input (`int`, `string`, `boolean`, `timestamptz`, or `PascalCase` entity type). Missing bindings fail at query time if reachable.
- `const $name = literal;` inlines a compile-time constant (`int`, `string`, `boolean`, `Type:id`). Passing a `const` name in runtime bindings is an error.

### Table and context mappings
```verdict
@database("postgres")

@table("workspace_members", user_id: "uuid", workspace_id: "uuid")
declare member(User, Workspace);

@table("app.documents", id: "uuid", workspace_id: "uuid", status: "text")
@primary_key("id")
@where(deleted_at == null and (visibility == null or visibility != $excluded))
declare active_doc(Document, Workspace, "published");

@context
declare token_group(User, Group);
```
- `@table("table_name", col1: "sql_type", ...)` maps columns left-to-right to the `declare` arguments. Schema qualification uses `"schema.table"`; mixed-case or special column names use quotes (`"deleted-at": "timestamptz"`).
- A concrete literal in a `@table`-mapped `declare` (e.g., `"published"`, `true`, `1`) filters that column by equality.
- Multiple `@table(...)` declarations for the same predicate/arity union their rows.
- `@context` marks a predicate supplied per request via `contextFacts` (evaluates empty when omitted). May be combined with `@table(...)` on the same predicate.
- `@primary_key("column")` and `@where(expr)` are optional annotations attached directly after `@table(...)`, each at most once per `@table(...)` declaration, in either order:
  - `@primary_key("column")` identifies a single mapped column as the table's primary key. The argument must be a single double-quoted string naming a column in the preceding `@table(...)` mapping; unquoted names, unmapped columns, multiple arguments, duplicates, and use without `@table(...)` (including `@context`-only declarations) are rejected.
  - `@where(expr)` attaches a SQL row filter:
    - Supports `col == null`, `col != null`, `col <op> literal|$const` (`==`, `!=`, `<`, `<=`, `>`, `>=`), `and` (higher precedence), `or`, parentheses, and quoted column names.
    - Non-null comparisons exclude rows where `col IS NULL`. Runtime `$globals` are forbidden in `@where`.
- Supported physical column types in `@table(...)`:

| Physical type | PostgreSQL | SQLite | Compatible logical types |
| --- | --- | --- | --- |
| `"text"`, `"varchar"` | Yes | `"text"` Yes | Entity identity, `string` |
| `"uuid"` | Yes | No | Entity identity, `string` |
| `"integer"` | Yes | Yes | `int` |
| `"bigint"` | Yes | No | `int` |
| `"boolean"` | Yes | Yes | `boolean` |
| `"timestamptz"` | Yes | No | `timestamptz` |
| `"timestamptz:s"`, `"timestamptz:ms"` | Yes | No | `int` (Unix seconds / milliseconds mapped to PG `timestamptz`) |

## 5. Rules, Static Facts, Operators, and Attributes

### Rules and static facts
```verdict
// Static ground fact (concrete ground terms only; duplicates are errors)
role_implies("admin", "editor");

// Rule with optional label
owner_read: allow(user: User, "read", doc: Document) if
  is_owner(user, doc) and
  not is_archived(doc);
```
- Multiple rules for the same predicate are additive (`or` alternatives); rule order never affects semantics.
- Bodyless rules with variables are invalid.
- Inline `test "..." { ... }`, `verify "..." { ... }`, and bare `assume ...;` statements (without `@data_invariant`) are ignored during library/SQL compilation. Bare assumptions stay at root scope and may omit the trailing `;`.
- Top-level script statements (`let`, `assert`, `commit`, `delete`, `query`, and calls such as `member(u, d)?`) are rejected during program compilation.

### Statement and block labels

Place an optional `label:` immediately before a statement or block, after any prefix annotations. For example, write `@context visible_input: declare visible(Document);` or `@table("items", id: "integer") @where(id > 0) items_decl: declare p(int);`. The directives `@database`, `@profile`, and `@tag` take no labels.

Labels on `declare`, `const`, `verify`, and `test` record provenance without changing program behavior. A label on an `@data_invariant` assumption supplies its identifier. Labels on rules, facts, and bare assumptions also share the root program namespace. Duplicate labels are rejected, including across tag blocks. The outer `verify` or `test` label belongs to that namespace. Labels inside the block have their own scope.

### Data invariants

```verdict
@data_invariant("single owner per document")
unique_owner: assume u1 = u2 if owner(u1, doc) and owner(u2, doc);

@data_invariant
assume not (archived(doc) and published(doc));
```

A `@data_invariant` directive declares a validated base-fact assumption at root scope:

- **Syntax:** `@data_invariant` or `@data_invariant("rationale")`, followed by an optional `<label>:` and `assume <conclusion> [if <premise>];` (trailing `;` is required). Empty `()`, non-string, or multi-argument rationales are rejected.
- **Identifiers and ordinals:** Labeled invariants use `<label>` as their `id` (sharing the root program statement-label namespace). Unlabeled invariants receive `#assume_<k>`, where `<k>` is the 1-based source-order ordinal across all top-level `assume` statements in the program, including both `@data_invariant` assumptions and bare `assume` statements.
- **Canonical `rule` text:** Computed from the parsed statement before specialization as `assume <conclusion>` or `assume <conclusion> if <premise>`. Leading `not` tokens on the conclusion are normalized by parity (for example, `not not p(x)` normalizes to `p(x)`). Negated multi-atom conjunctions render as `assume not (a and b)`.
- **Conclusion and premise forms:** Positive conclusions must be a single atom (predicate or comparison) and require an `if <premise>`. Negated conclusions allow a single atom or a conjunction (`not (a and b)`) and may omit `if <premise>`. Even `not` prefixes (`not not ...`) cancel by parity inside conclusions (including nested parenthesized atoms and conjunction items), whereas disjunction (`or`) and any odd inner `not` inside conclusions are rejected. Premises may use `and` and `or`.
- **Validation rules:**
  - Every referenced predicate must be a declared base predicate (`declare`, `@table`, or `@context`) with no derivation rules; undeclared and derived predicates are rejected.
  - Compile-time `const $name` constants are inlined; runtime `declare $name` variables and unknown `$name` references are rejected.
  - Under the `"authorization"` profile, `allow`, `deny`, and `authorize` are rejected.
  - Every variable must be range-restricted (bound by positive predicate atoms or `=` unification) in every `or` premise branch, or in the positive conclusion atoms for a bodyless negated invariant.
  - Variable type qualifiers must agree, every atom must match a declared predicate signature, comparison operands must share a logical type, and ordering comparisons (`<`, `<=`, `>`, `>=`) on entity identities are rejected.
- **Compiler lowering and enforcement:** The compiler uses active `@data_invariant` assumptions to simplify queries and proof witnesses without checking them against the database; the host or database schema must enforce every active assumption. An invariant referencing a `@context` predicate applies only when every referenced `@context` predicate has at least one fact in `contextFacts`.

### Statement tags

Separate tags in an `@tag` header with commas, as in `@tag(#a, #b)`. Separate postfix tags with whitespace, as in `p(1) #a #b;`. Place postfix tags after a rule or ground fact, before the optional semicolon. Tags record metadata without changing validation, inferred types, or generated SQL.

```verdict
@tag(#imported, #source:okta) {
  member(User:alice, "editor") #tx:99812;
  can_edit(u) if member(u, "editor") #note:"editor access";
}
```

Use `#key` or `#key:value` with no spaces around the punctuation. Keys match `[a-zA-Z_][a-zA-Z0-9_-]*`. Unquoted values match `[a-zA-Z0-9_.-]+`. For other nonempty values, use a double-quoted string with the usual escapes.

A tag block applies its tags to every enclosed rule and fact. Nested blocks and postfix tags add to the inherited set. Each distinct key and value pair appears once, sorted by key and then value. Declarations remain visible outside the block, and statement labels inside a tag block still share the root program label namespace. Keep `@database`, `@profile`, `@data_invariant`, bare `assume`, `test`, and `verify` blocks at root scope; assumptions do not accept postfix `#tag` annotations.

### Operators and precedence (highest to lowest)
1. Comparisons (non-associative): `=`, `!=`, `<`, `<=`, `>`, `>=` (also callable as `eq(a, b)`, `neq(a, b)`, `lt(a, b)`, `lte(a, b)`, `gt(a, b)`, `gte(a, b)`).
2. Prefix `not`.
3. `and`.
4. `or`.
Parentheses `( ... )` override grouping.

- `=` unifies operands (can bind an unknown variable).
- `!=`, `<`, `<=`, `>`, `>=` require bound operands. Ordering mismatched primitive types evaluates to `false`; ordering identities is invalid.

### Dot attribute access
In rule bodies, `var.attr` lowers to `has_attribute(var, "attr", fresh_var)`. Each occurrence creates an independent fresh variable; bind `age = user.age` when testing the same attribute value multiple times.

## 6. Profiles and Negation

- **`authorization` profile (default for programs):**
  - `authorize` is reserved (cannot appear in rule heads, bodies, static facts, or `declare`).
  - `allow` and `deny` are terminal (cannot appear in rule bodies).
  - Synthesizes `authorize(actor, action, resource) if allow(actor, action, resource) and not deny(actor, action, resource)`.
  - Default negation mode is `fact_only`: `not pred(...)` may only negate a base fact predicate with no derivation rules (double `not not` cancels; negated compounds/comparisons are rejected).
- **`general` profile:**
  - `allow`, `deny`, and `authorize` are ordinary user predicates.
  - Default negation mode is `unrestricted` (must still be stratified—no recursion through negation).
