# IMP-048: Insertion hint as a selection kind: move DEC-025's hint onto the selection mechanism (CPT-005)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From SL-008 design (DEC-067, 2026-12-05). SL-008 builds the selection
mechanism's shape (CPT-005: anchor, resolver, read-time validity, policy,
marker) with only the transient kind. The insertion hint (DEC-025;
`cell-hint`/`set-hint`/`take-hint` in `src/wm/cell.lisp`) is the same idea
with a consume policy, kept parallel until this lands. Sequence after SL-007,
which renames the hint's code.
