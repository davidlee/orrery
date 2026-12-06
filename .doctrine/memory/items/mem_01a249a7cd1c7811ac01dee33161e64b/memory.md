`selection-shortening` (src/model/selection.lisp) measures the change in the FOCUS window's lineage length across `edit-lineage`, and `edit-through-selection` stores `(max 0 (- level shortening))`.

Consequence, which a code review got wrong: a level kept across an edit made through the selection is never stale.

- collapse (fn returns a child of the selected container): shortening +1, level drops one.
- fn wraps the selection in a new container: the selection sits one level deeper, shortening -1, level rises one.
- an edit above the selection does not change the distance from the focus to it.

DEC-064s "Known gap: an edit that adds or removes a container between the window and the selected container shifts the selection by a level" is about edits NOT made through the selection (a rule or params rebuild that inserts a container above it).

`selection-in-tree` (RSK-011) therefore only has to re-point the tree, not recompute the level.