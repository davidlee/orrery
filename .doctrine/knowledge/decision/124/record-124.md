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



## Reconciled (SL-012 reconcile, 2026-12-07; RV-064 F-7)

The title and choice now say tree-swap-items, three replants through a placeholder, matching the amendment above; that amendment's note that the fields still say tree-swap-windows no longer holds. The alternatives gain PHASE-07's Opus review N2 (one walk instead of three replants), declined in the run. User assent at reconcile, 2026-12-07.


## Amended (SL-040 reconcile, 2026-12-20; RV-266)

`:swap` is retired as a drag kind. A `:move` with Alt held swaps places, across the tiled tree and the floats (DEC-371). `tree-swap-items` is its same-tree case, and `swap-last` is unchanged.
