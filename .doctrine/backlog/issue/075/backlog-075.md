# ISS-075: Test suites share one package: a top-level name defined twice in t/ silently replaces the first

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Every test file, unit and integration, is in package `orrery/tests`. A second
top-level DEFUN of a name replaces the first with only SBCL's "redefining"
warning, which load noise buries; lint reports 0 warnings.

Seen twice (2026-12-24, SL-051 PHASE-05):

- `fire-fault`: t/fixtures/faults.lisp (one argument, unit suite) and
  t/chrome-headless.lisp (three, integration suite). Only `just perturb`, which
  loads both suites into one image, ran the unit suite with the wrong one: nine
  SCOPE tests failed there while `just gate` was green. Fixed in SL-051 by
  renaming the fixture's to `trip-fault` (f4262cad).
- `focused-after`: t/pending-split.lisp:47 `(wm command)` and t/embeds.lisp:208
  `(wm command &rest arguments)`, both unit suite. Still present; which one the
  pending-split tests run depends on load order.

Two more present, both seen in the build log's "redefining" lines (2026-12-26,
SL-039 PHASE-01):

- `rect-form`: t/fixtures/oracle.lisp and t/tree-literal.lisp, both `(rect)`.
- `link-to`: t/saver.lisp and t/headless.lisp, both `(target name)`. If the two
  bodies agree, one belongs in t/fixtures/ (STD-003).

The same can happen to the WM's own names: a test helper called `edited-tree`
replaced `orrery.wm:edited-tree` in that phase and about 1000 checks failed. It
was renamed before the commit.

CHR-031 and IMP-043 propose the check, by reading the files and by counting
lint's redefinition warnings.

Fix: rename `focused-after` apart, settle `rect-form` and `link-to`, and add a check (lint or a gate step) that
fails on a top-level name defined in more than one file under t/.
