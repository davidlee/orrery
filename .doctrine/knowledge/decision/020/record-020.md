Decided in SL-004 design (inq-addressing, option A; user assent 2026-12-04). Fulfils IMP-021.

Container-level edits (tree-set-rule, tree-set-param) take a target: :root or a window. One resolver maps a target to a container.

| input | resolver returns | edit returns |
|---|---|---|
| :root | the root container | the edited tree |
| a window in the tree | the container holding it | the edited tree |
| a window not in the tree | nil | the input tree, eq |
| nil | type error | type error |

Window-level edits (swap, promote, set-weight, move-edge, directional move) require a window; nil is a type error; an absent window leaves the tree unchanged.

tree-container-of loses its root fallback. set-rule and cycle-rule pass :root explicitly when nothing is focused, so a layout can be chosen on an empty cell. With a focused window that is not in the tree they do nothing; they do not fall back to the root.

Rejected: two functions per edit (B), duplicates each container-level edit; edit-root / edit-container-of with container-to-container functions composed by callers (C), changes every caller and removes two members of the tree-<verb> vocabulary.



Note 2026-12-05 (SL-008 reconcile, RV-041 F-8; user reply "agreed"): container-level commands also reach a container through the seat selection's resolver (edit-through-selection); set-rule and cycle-rule default to it. The target type is unchanged: it gains no selection form (DEC-064). An explicit target voids the selection.
