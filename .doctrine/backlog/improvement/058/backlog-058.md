# IMP-058: Selection names its container by id, so it survives tree edits

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Follow-up named by SL-009's design (§ Decisions and open questions; Non-Goals:
"the selection surviving tree edits"). SL-008's lifetime rules (DEC-069,
DEC-083) keep the selection positional; a container now carries a stable id
(SL-009, DEC-087), so the selection can name its container by id and be
re-found with `find-container` after any edit.

Note 2026-12-06: RSK-011 (a selection kept by `eq` across a stamping
`edit-tree`) is resolved without ids, by storing the selection against the tree
the cell keeps (`selection-in-tree`). Migrating the selection to a container id
stays worth doing on its own terms; it is no longer that risk's remedy.
