# IMP-014: Integration helpers: one await convention

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the SL-002 PHASE-05 test-helper review (DEC-016). `await-text` and `bind-and-wait` assert; `await-recorded` and `await-marks` return a boolean for the caller to assert. Pick one convention (e.g. predicates plus `is-eventually` at the call site), so a helper's name says whether it fails the test.
