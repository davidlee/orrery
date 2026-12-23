# CHR-053: Two test helpers named focused-after redefine each other (t/pending-split.lisp, t/embeds.lisp)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Seen during SL-049 PHASE-01's gate (2026-12-23): `WARNING: redefining ORRERY/TESTS::FOCUSED-AFTER in DEFUN`. `t/pending-split.lisp:47` takes `(wm command)`, `t/embeds.lisp:208` takes `(wm command &rest arguments)`; whichever loads last wins for both suites. STD-003: one helper per idea, in `t/fixtures/`. Lint stays at zero because lint does not count test-load warnings.
