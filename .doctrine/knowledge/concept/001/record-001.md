# CPT-001: Cell: one context on one output

A *cell* is one context on one output (ADR-005). With one output and one
context the whole matrix is a single cell, so code is written against the
cell from the start.

A cell owns:

- one layout tree (ADR-004);
- its floating boxes, on a layer above the tree;
- its view state: the camera over a scrolling strip.

Windows attach to many cells, at most once per cell. Each membership is
independent: position and weight in one cell say nothing about another.

A cell outlives its output. When an output goes away, its tree is grafted
into a surviving cell of the same context, and can be restored when the
output returns.

A plan is scoped to a cell, so there is no global rect-per-window index
(ADR-005, Negative).
