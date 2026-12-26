# ISS-085: The perturbation script prints an empty failed-tests line when a row's own check stops the run

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

A row in `scripts/perturb-defaults.lisp` may refuse to run: the `rule-defaults-*`
rows (SL-039 PHASE-02) stop when a shipped key is missing from the row or keeps
its value. The child then exits before any test, and the console shows

    rule-defaults-run-h: FAIL
      failed tests:
      log: ...

The reason, with the key's name, is in the log alone. The empty list reads as if
the tests had passed.

Cause: the report prints `(failed-tests log)`, which finds test-failure headers
only.

Fix: when a failed run names no test, print the error from the log instead of the
empty list. IMP-134 (the driver has no test) is the wider gap.
