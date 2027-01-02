# CHR-065: More helpers are shared between test files outside t/fixtures (STD-003)

STD-003: no test file defines a helper that another test file uses. SL-058's audit (RV-329, F-16) moved the fifteen that the display
tests use. Others are left, for example `host-wm`, `home-cell`, `float-tree-wm`, `select-group` and `command-wm`. Find them by
script: each `defun`, `defmacro` and `defparameter` of a `t/*.lisp` file that another such file names. Near CHR-031 (a check
for names defined twice), which could report these too.

## Survey (2027-01-02, on e1f90ed1)

Finding them by name gives mostly false hits (locals, suite names). What works is STD-003's own check: compile each test file alone
over the support code and collect the undefined names. FiveAM's `test` quotes its body and compiles it only when the test runs,
so the check must expand `test` to a `defun`, or it misses most of them. It does not see a class named only as a quoted symbol.

74 helpers of one test file are used by another: `floating-containers` 13, `chrome` 9, `commands` 7, `tier-visibility` 7,
`embeds` 6, the rest four or fewer each. Not counted: the suite runner's own (`workers.lisp`, `run-suite.lisp`).

Three names are defined twice, and the later definition wins: `focused-after` (`embeds`, `pending-split`),
`*context-attributes*` (`events`, `restart-state`), `link-to` (`headless`, `saver`, which differ in what they do with an old link).

## Sketch (agreed 2027-01-02)

1. Move the 74 into `t/fixtures/`, one file per concept, existing files first; new ones for embeds, floats and trees. Merge helpers
   that do one job.
2. Leave the runner where it is: it is not a test file. Move only `lacking`, which three headless tests use.
3. Make the three double names one each, or two names.
4. Keep the check as a recipe, `just isolation`, reporting names defined twice too, which would close CHR-031. About 20 s, so not
   in the gate.

No test's behaviour changes. The number of checks must stay the same. Gate, then `just perturb` without a core limit (ISS-094).

## Done (2027-01-02)

- The shared helpers are in `t/fixtures/`, with new files `trees`, `commands`, `floats`, `embeds` and `capabilities` (`lacking`).
  Five that need a launched or live session are in `t/headless.lisp`, which STD-003 counts as support for integration files.
- Merged: `nth-item` and `nested-item` into `item-at`; `tree-ids` into `tree-container-ids`; three circular-list helpers into
  `alexandria:circular-list`. The three double names are one definition each: `headless`'s `link-to` did all that `saver`'s did.
- `just isolation` (`scripts/isolation.lisp`, 12 s on two cores) also checks the support files themselves. That found two
  more, both fixed: a fixture used `seat-in-mode` of `t/seat.lisp`, and `oracle.lisp` repeated `rect-form`. Seeded faults of each
  kind were reported. It compares names per kind (function, variable, type, test), so a suite may share a function's name.
- Gate green; lint clean on an empty cache. Unit: 5787 tests, 43398 checks, as before (one run of four gave 43399).
- Integration: 256 tests, as before; its number of checks varies from run to run on the old tree too (2178 to 2185).

Open: on two cores the integration suite fails more often than on the parent commit, in the two tests of ISS-094 (and once in
`a-refused-bind-is-never-ready`). Runs with a failure: 8 of 8 against 1 of 8; with a full garbage collection before the suite, 4 of
5 against 2 of 5. Alone, the two pass 12 of 12 on both trees. Test order, run time and image size are the same. The cause of
the difference is not known. Without a core limit `just integration`
passed 3 of 3 (21 s each) and the full `just perturb` passed, so it was landed; ISS-094 holds the race.
