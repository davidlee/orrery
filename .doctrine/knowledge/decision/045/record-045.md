# DEC-045: Render order and failure policy: prepare then emit; one function sends sync and commit; a failing chrome item is skipped, reported and retried

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


Note 2026-12-04 (Codex review of the inquiry, accepted): the emit order is attach, damage, sync_next_commit, commit, with argument checks before the sync, because the generated request wrappers do work of their own (vendor/cl-wayland-client/codegen.lisp); only the commit follows the sync. A failed item is destroyed, not left with old content (DEC-051). The design writes out buffer ownership: release while a buffer is current, a surface destroyed before release, and a prepared buffer that never commits (DEC-044).