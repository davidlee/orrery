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

## Sketch (proposed, not agreed)

1. Move the 74 into `t/fixtures/`, one file per concept, existing files first; new ones for embeds, floats and trees. Merge helpers
   that do one job.
2. Leave the runner where it is: it is not a test file. Move only `lacking`, which three headless tests use.
3. Make the three double names one each, or two names.
4. Keep the check as a recipe, `just isolation`, reporting names defined twice too, which would close CHR-031. About 20 s, so not
   in the gate.

No test's behaviour changes. The number of checks must stay the same. Gate, then `just perturb` without a core limit (ISS-094).
