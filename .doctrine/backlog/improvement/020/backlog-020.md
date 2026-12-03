# IMP-020: active-child rebuilds window lists per child and history window (O(H x N) per container)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Source: SL-003 PHASE-03 review, F-10 (inference, not measured).
`active-child` → `child-holds-p` → `tree-contains-p` rebuilds `tree-windows`
for each child and each history window, at every container: O(H × N) per
container. Fine at today's sizes; revisit if the focus history grows without
bound or trees get large (e.g. one pass mapping window → direct child).
