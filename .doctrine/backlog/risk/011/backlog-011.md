# RSK-011: A selection kept across edit-tree points into the unstamped tree when the edit makes a container

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found in SL-009 PHASE-03 (phase sheet R2). Since SL-009 PHASE-03, `edit-tree`
(src/wm/cell.lisp) stores `(stamp-ids result minter)`. `stamp-ids` returns the
result itself (eq) only when every container already has an id; otherwise it
returns a copy along the path to each unstamped container.

`edit-selected-container` (src/commands/commands.lisp) keeps the seat's
selection as returned by `edit-through-selection`, which points into the
function's result by `eq`. If FN ever makes a new container (a group, a wrap),
the stored tree is a stamped copy and the kept selection no longer names a
container of the cell's tree, so the selection is lost or stale.

Today no FN passed there makes a container (`container-with-rule` and the
rule/param edits rebuild in place, keeping ids), so nothing fails. Remedy
options: re-resolve the selection by container id after the edit
(`find-container`), or have callers stamp before selecting.

Done 2026-12-06, without ids: `selection-in-tree` (src/model/selection.lisp)
keeps the selection's window, level and history but stores it against the tree
`edit-tree` returned, so stamping's copy no longer voids it, and
`edit-selected-container` uses it. The level needed no work:
`edit-through-selection` already adjusts it by the focus's lineage-length change,
which covers a container added below the selection as well as a collapse.
Residual, unchanged: an edit that replaces the selected container leaves the
level naming its replacement, which is what a collapse did before.
IMP-058 (a container id) stays open for its own reasons, not as this remedy.

Note 2026-12-14 (SL-031 reconcile, RV-155 F-7; user reply "yes"): the residual above is gone. A kept selection is re-found by its item (DEC-277), not by a level, and the command carries it across the stamp only from the exact stamped tree (DEC-276, ISS-037).
