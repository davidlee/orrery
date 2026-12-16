# CHR-044: Headless river fixture deletes its log when the test body returns

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`call-with-headless-river` made a `/tmp/orrery-river-tmp*.log` for each river
and never deleted it; 79,779 had gathered by 2026-12-16. `with-log-file`
(`t/fixtures/directories.lisp`) now deletes the log when its body returns and
keeps it on any other exit. A failed check does not unwind, so its log goes too.

Verified on the landed commit: gate green, integration 1203 checks, no file left
in a `TMPDIR` of its own.
