Decided in SL-004 design (inq-edge-climb, option A; user assent 2026-12-04). Implements SL-003's decision that an edge resize passes to the nearest ancestor that has the edge.

An edge-move handler returns nil when its container has no such edge for the child, and a container, possibly the same one, when the edge is its own. The same container means the edge exists but cannot move (a side is at the floor). The climb continues on nil and stops on any container.

- share-h, share-v (default handler): nil across the axis and at either end.
- master-stack: nil for the master's left, top and bottom and for a stack window's right.
- overlay: always nil, so resizing a tab resizes the tab container in its parent. (Before: overlay ignored edge moves.)

At each ancestor the handler is called with the child of that ancestor that holds the window (the lineage pair, DEC-023). delta is a fraction of the extent of the container whose edge moves; the floor is measured against the same extent. At the root, with every level answering nil, the tree is returned unchanged.

Rejected: reading the direction handler's step answer as 'has this edge' (B), wrong for overlay, whose children have steps and no edges; comparing rects from the rule's placements (C), the probing set aside in DEC-022.
## Note (2026-12-08, SL-019 reconcile, REV-024; user reply "approved")

master-stack's nil cases are now per column (SL-019 design § Moving an edge): the master's edge towards an empty column, `:top` and `:bottom`, and a column window's outer edge. Answering the container itself stays move-edge's only; `(:replace …)` is a step answer.
