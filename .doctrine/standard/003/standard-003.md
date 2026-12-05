# STD-003: Shared test support lives in t/fixtures/, one helper per idea

## Statement

- A function, macro or variable that more than one test file uses lives in
  the `t/fixtures/` module (one file per concept, loaded first), or in
  `t/tree-literal.lisp` / `t/named-trees.lisp`. For integration files only,
  `t/headless.lisp` is support code too.
- No test file defines a helper another test file uses. A helper reached only
  by load order is a defect.
- One helper per idea: a second helper that does the same job is merged into
  the first. A helper with one user stays beside that user.

**Note:** `required` mandates this standard.

## Rationale

DEC-072. Before SL-007, shared helpers sat in ordinary test files and were
reached by load order, and parallel one-job helpers had grown (RV-022 F-7,
RV-029 F-2/F-4/F-5). A test file that runs alone must load; a reader must find
a helper in one place.

## Scope

Applies to `orrery/tests` and `orrery/integration`.

## Verification

The isolation load: each unit test file loads alone after the fixtures, and
each integration file alone after the fixtures and `t/headless.lisp` (SL-007
design § Gates, at the end of the slice). Code review for duplicate helpers.

## References

- DEC-072, DEC-076; SL-007 design § Test fixtures
- STD-002
