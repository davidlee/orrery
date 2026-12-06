# DEC-124: Drag swap uses a new tree-swap-windows where each window takes the other's place and weight; one plan hit test serves marker and drop; swap-last is the key twin

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Amended (SL-012, 2026-12-06)

The place-and-weight swap is `tree-swap-items (tree a b)`, over any item (a
window or a container) rather than a window, because the container cases
(SL-014, IMP-076; requested in RFC-002) need the same edit and a second one
would duplicate it. Semantics unchanged from the choice above, with two
refinements the choice left implicit: the edit is three `replant`s through a
placeholder (two cannot work when the lineages share containers), and it
returns TREE unchanged when either item is the root or one item holds the
other. The choice and title fields still say `tree-swap-windows`; this
amendment governs. Source: user, 2026-12-06, conveying RFC-002 / IMP-076.