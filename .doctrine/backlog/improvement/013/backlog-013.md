# IMP-013: Test commands: one recording log

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the SL-002 PHASE-05 test-helper review (DEC-016). `*recorded-seats*` and `*marks*` (t/headless.lisp) are parallel logs, each with its own reader and await (`await-recorded`, `await-marks`). Merge them into one tagged log with one await. Deferred because it rewrites the assertions in six tests.
