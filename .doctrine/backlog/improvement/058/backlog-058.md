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

## Sequencing, 2026-12-09 (RFC-004, composition with RFC-003)

Agreed by the user: this item runs directly after IMP-113 and before IMP-093,
as its own item. This is a ruling on the path, not on the ideal.

- IMP-113 changes which tree a selection is resolved against, and IMP-093 gives
  a cell several trees. A selection keyed by an `eq` tree
  (`src/model/selection.lisp:32`) is reworked at both steps; one keyed by a
  container id is not.
- Kept out of IMP-113 because IMP-113 promises no behaviour change and this
  changes behaviour: a selection survives edits that now drop it.
- Containers already carry ids from the WM's one minter (DEC-085). To check
  first: that every edit (group, normalise, wrap, unwrap) keeps the id of each
  container that survives it.
