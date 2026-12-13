# A no-op edit through the selection revives a selection an unrelated edit voided

Found in SL-031's design (inq-2, 2026-12-13), by reading; Codex found it
independently. No test yet.

`edit-through-selection` and `unwrap-selection` return the selection they were
given when nothing applies (`src/model/selection.lisp:360`, and the
"unchanged" branch of `edit-through-selection`). `edit-through-seat-selection`
(`src/commands/commands.lisp:312`) hands the result to `selection-in-tree`,
which re-points any selection whose tree is not the stored one
(`selection.lisp:300-314`). A selection already void by DEC-069 is
re-pointed at the current tree and applies again.

Scenario: raise the selection; a window is adopted (a tree edit, no focus
change), which voids it; run `unwrap` with nothing to unwrap. The old level
comes back against the new tree.

Fix: SL-031 inq-3's stamping pair. `selection-in-tree` carries a selection
across only when it was made against the tree the edit returned.
