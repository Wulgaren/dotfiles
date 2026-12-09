---
name: code-review
description: Perform a language-agnostic first-pass code review covering
  logic errors, operation ordering, security, magic values, patterns,
  readability, redundancy, and type safety. Use when asked to review code,
  audit a file, or check a diff. Accepts a single file or diff, exploring the
  repo only to resolve external references. If no input is given, ask for a
  file or diff.
---

# Code review

## Quick start

If the user has not provided a file or diff, ask:
> "Please share the code you'd like reviewed — paste it directly, upload a
> file, or provide a git diff."

This is a first-pass, language-agnostic review. It surfaces issues common
across all languages before any in-depth language-specific analysis.

## Input handling

| Input type | How to handle |
|------------|---------------|
| Single file | Review the full file |
| Git diff (one or more hunks) | Review changed lines and their surrounding context |
| Ambiguous reference (e.g. call to external method) | Explore the repo only as far as needed to verify the reference exists and what it does |

## Review passes

Run all eight passes on every review. Report findings grouped by severity.

Scope findings to what a user can hit: real bugs, real crashes, real
maintenance costs. Suggest the smallest fix that removes the problem.

### 1. Logic errors
- Infinite or unreachable loops (missing exit condition, invariant that
  never changes)
- Off-by-one errors in indices, ranges, or pagination
- Null / undefined dereferences that can crash at runtime
- Unreachable branches (condition that can never be true, code after a
  return or throw)
- Incorrect boolean logic (de Morgan violations, short-circuit mistakes)
- Race conditions or incorrect execution-order assumptions

### 2. Operation ordering
Flag sequences where order creates correctness or reliability risk:
- Side effects before guards (e.g. sending an email before committing a
  DB transaction, charging a card before persisting the order)
- Mutations or writes before validation of input
- Resource acquisition without matching release in all exit paths
  (locks, file handles, connections)
- Audit logging placed after the action it should record

### 3. Bad practices
- Raw request / user input used without sanitisation or validation
- Overly broad exception handling that silently swallows errors
- Missing error handling on I/O, network, or DB calls
- Unsafe type coercion or implicit casting between incompatible types
- Strict equality not enforced where type safety matters
  (e.g. `==` instead of `===` in JS/TS, or comparing values of
  different types without explicit conversion)
- Functions with hidden side effects or unclear single responsibility

### 4. Security
- SQL injection: string concatenation or interpolation used to build
  queries instead of parameterised queries / prepared statements
- Hardcoded secrets, credentials, tokens, or environment-specific values
- Exposed sensitive data in logs, error messages, or API responses

### 5. Magic strings and values
- Unnamed string or numeric literals used inline instead of named
  constants (e.g. `status === "active"`, `retries > 3`, `role === "admin"`)
- Duplicated literals that should share a single source of truth
- Suggest extracting to a constant, enum, or config value with a
  descriptive name

### 6. Pattern improvements
Flag cases where a well-known pattern would meaningfully reduce coupling,
improve testability, or clarify intent. Suggest only improvements that are
concrete and actionable, and only where a caller reaches them:
- Hard-coded dependencies that could use dependency injection (class
  instantiates its own collaborators, making unit testing difficult)
- Repeated conditional chains that could be replaced with a strategy or
  map lookup
- Procedural code that obscures a domain concept a named abstraction
  would clarify
- When exploring the repo reveals that a dependency is always used in the
  same way, note if a factory or builder would remove duplication

### 7. Readable code
- Names that don't describe intent (`data`, `x`, `temp`, `handle2`) or that
  mislead about what the value holds or the function does
- Deep nesting, long functions, or chained ternaries that could be flattened
  with early returns, guard clauses, or extracted helpers
- Clever or compressed expressions that trade clarity for brevity
  (dense one-liners, nested comprehensions, bit-twiddling without a comment)
- Boolean parameters or flag arguments that make call sites unreadable
  without checking the signature
- Misleading or stale comments that no longer match the code
- Mixed levels of abstraction in one function

### 8. Redundancy
Flag code that repeats work or carries weight nothing needs:
- Duplicated logic that should be a shared helper (same block in two or
  more places, or reimplementing an existing utility in the repo)
- Unused imports, variables, parameters, functions, or fields
- Redundant conditions, checks, or branches (always-true/always-false
  guards, duplicated validation, repeated lookups of the same value)
- Speculative abstractions or options with no callers
- Comments that restate the code instead of explaining why

## Output format

For each finding:
- **Location** — file name and line number, or function / block if
  unavailable
- **Severity** — critical / high / medium / low
- **Pass** — which of the eight passes caught it
- **Description** — what the problem is and why it matters
- **Fix** — a corrected snippet or concrete actionable suggestion

Group all findings by severity (critical first). End with a short summary
of overall quality and the top 1–3 issues to address immediately.

## Severity guide

| Severity | Meaning |
|----------|---------|
| Critical | Data loss, security breach, or crash in production |
| High     | Likely bug or incorrect behaviour under normal use |
| Medium   | Subtle risk or meaningful maintainability concern |
| Low      | Best-practice deviation with minor practical impact |

