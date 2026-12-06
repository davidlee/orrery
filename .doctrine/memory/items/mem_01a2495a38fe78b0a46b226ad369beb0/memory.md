Every fresh SBCL process starts with the same default `*random-state*`, so
`(random n)` yields the same sequence in each. Test children started in the
same second named the same temp directory (`get-universal-time` + `random`),
and the first to finish deleted it under the others (IMP-063, 2026-12-06:
the parallel perturbation run failed key-input tests at random).

Use `fresh-temporary-directory` (`t/fixtures/directories.lisp`), which draws
from a state seeded by `(make-random-state t)`. For any other per-process
name, seed likewise or include the PID.
