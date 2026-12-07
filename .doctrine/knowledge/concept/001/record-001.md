# CPT-001: Cell: one context on one output

A *cell* is one context on one output (ADR-005). With one output, each
context has a single cell (DEC-093), and code is written against the cell.

A cell owns:

- one layout tree (ADR-004);
- its floating list, on a layer above the tree (the box itself is per window
  for now, IMP-094);
- its view state: the camera over a scrolling strip.

Windows attach to many cells, at most once per cell, as a tree leaf or a
floating entry. Each membership is independent: position and weight in one
cell say nothing about another. The exception, for now, is the floating box,
which every cell where the window floats shares (ADR-005).

A cell outlives its output. When an output goes away, its tree is grafted
into a surviving cell of the same context, and can be restored when the
output returns.

A plan is scoped to a cell, so there is no global rect-per-window index
(ADR-005, Negative).
