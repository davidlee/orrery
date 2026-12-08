# POL-002: Every slice ends with the default-perturbation run green

## Statement

A slice that changes orrery's code or tests does not close until
`just perturb` (every shipped default perturbed at once, both suites run
once) passes on its final tree, beside `just gate` and `just integration`.
The result is part of the slice's closure evidence.

## Rationale

STD-001 (tests supply the config they read) is checkable only by running the
suites against changed defaults; a search cannot prove that a test binds what
it reads. The full run takes about a minute and a half, too long for
every phase, so the everyday gate perturbs only the style
(`just style-independence`), and the slice end perturbs everything. One run
with every default perturbed replaced a run per default (ISS-027): it loads the
host like one `just integration`, and a failed test names what it read;
`just perturb NAME` perturbs one default, to tell which.

## Scope

- Included: every slice that touches `src/`, `t/` or the shipped keymaps.
- Excluded: doctrine-only and docs-only slices.

## Verification

The audit records the run (pass or the failed tests) in its synthesis; `/close` checks it.

## References

- STD-001; `scripts/perturb-defaults.lisp`; SL-007 design § Checking the rule
- POL-001 (the other closure gate)
