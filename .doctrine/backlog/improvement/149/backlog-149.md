# IMP-149: move-selection resolves the selected item twice: its settle callback re-walks the lineage edit-run already resolved

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`move-selection` (`src/model/direction.lisp:343`) passes `edit-run` a settle
callback. To find the rule of the run's old holder, that callback calls
`(selected-item selection tree focus history)` and `lineage` a second time,
although `edit-run` has already resolved the selected item for the same tree
and history. The behaviour is correct, because both resolutions read the same
inputs. The cost is cohesion: two resolutions of one selection per edit, where
DEC-064 asks for one resolver.

A candidate shape: `edit-run` hands its settle function the resolved item, or
the old holder, so callers do not resolve again.

Origin: RV-151 F-8 (SL-031 checkpoint, tolerated) and RV-155 F-5 (SL-031
audit, follow-up). SL-031's boundary held `direction.lisp` unchanged (design
§ Where the boundary sits), so the fix was out of scope there.
