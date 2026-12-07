# IMP-097: Re-export the float style readers through the orrery facade

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by the pi review of SL-016 PHASE-01 (2026-12-07). PHASE-01 added the
style values `float-offset`, `float-margin` and `float-shadow` and exported
their readers (`style-float-offset`, `style-float-margin`,
`style-float-shadow`) from `orrery.model`. The user-facing package list in
`src/packages.lisp` re-exports every other style reader (`;; styles`), and the
`orrery` facade is pinned by `*facade-exports*` (t/layers.lisp). The new
readers are in neither, so the REPL cannot read the new slots by their public
names. `set-style` with the new keywords works already. Decide whether the
facade should carry them (likely yes, for symmetry) and add them with the
facade test.
