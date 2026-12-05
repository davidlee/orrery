# POL-002: Every slice ends with the default-perturbation run green

## Statement

A slice that changes orrery's code or tests does not close until
`sbcl --script scripts/perturb-defaults.lisp` passes every row on its final
tree, beside `just gate` and `just integration`. The result is part of the
slice's closure evidence.

## Rationale

STD-001 (tests supply the config they read) is checkable only by running the
suites against changed defaults; a search cannot prove that a test binds what
it reads. The full run takes minutes, too long for every phase, so the
everyday gate runs only the style row (`just style-independence`), and the
slice end runs all rows.

## Scope

- Included: every slice that touches `src/`, `t/` or the shipped keymaps.
- Excluded: doctrine-only and docs-only slices.

## Verification

The audit records the run (rows passed) in its synthesis; `/close` checks it.

## References

- STD-001; `scripts/perturb-defaults.lisp`; SL-007 design § Checking the rule
- POL-001 (the other closure gate)
