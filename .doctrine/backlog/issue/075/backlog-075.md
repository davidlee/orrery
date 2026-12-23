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

Fix: rename `focused-after` apart, and add a check (lint or a gate step) that
fails on a top-level name defined in more than one file under t/.
