`showing-cell` takes a window (DEC-245). Eight command sites act on a subject that may not be one, and they ask `presented-cell`.

The seat's selection — `change-selection` (`src/commands/commands.lisp:245`, `:246`), `focus-sibling` (`:268`), `edit-through-seat-selection` (`:300`), `move`'s history read (`:544`), `item-to-adjacent` (`:795`). A selection stands for the focused window or for a container, up to the cell's root, and it is a function of a tree: each of these reads the cell's tree to interpret it and writes the tree back.

A `:root` target — `edit-command-container` (`:345`) and `edit-command-container-knowing-root` (`:351`), which `set-rule` and `cycle-rule` reach with `:root`; `cycle-root-rule` does exactly that. `:root` names a cell's root, not a window.

Why not widen the resolver to containers: asking which cell holds a container means searching cells for it, because a selection cannot be evaluated without a tree to evaluate it against. DEC-245 foreclosed the search — a window may be a member of two cells, and so may a container.

Why not resolve through the seat's focus: under a pad the selection outline is drawn from the composed display's tree (RFC-003 §2.4), so neither the presented cell nor the focus's cell is the right answer then. That is IMP-114's to settle, with IMP-058 supplying the id-keyed selection it needs.

So the table records, for these eight, that they ask for the cell the pass presents, and that the cell holding a container subject as shown is IMP-058's question. IMP-058 runs directly after this slice; nothing here makes it harder, and no new `eq`-tree key is added.



Note 2026-12-13 (IMP-058 scoping; user reply "yes"): `DEC-261` (accepted 2026-12-11) replaces this record's selection rows. Its command readers, `CLOSE-WINDOW`'s selection among them, take the seat's resolved focus, and `SL-029` carries that out as `focused-cell`. The objection above to resolving through the focus assumed the selection outline is drawn from a composed display *tree*. The floats-only overlays (`DEC-257`; `RFC-003` §1, §2.4) compose a plan, not a tree, so the objection no longer applies. A selection lies on its focus's lineage, so the cell that shows its subject is the cell that shows the focus. That meets `RFC-003` §2.6's rule, and under `IMP-093` the tree is the one in the cell's forest that holds the focus. `IDE-024` reopens the question, since there one container can be drawn twice (`RFC-003` §2.7, `RFC-004` T4). The `:root` rows stand.
