# DEC-507: *default-rule* names a new root's rule; at restore, a root-only default gives way to a share below the root

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->



## Amended 2026-12-28 (SL-039 reconcile, RV-316 F-8; user reply "yes")

`release-restore` reads `*default-rule*` too. When the hold is released, before a saved state is applied, the first context and the pinned one take it if nothing has edited their roots since the start, so a default set in the init file reaches them (user ruling, 2026-12-26; SL-039 PHASE-06).
