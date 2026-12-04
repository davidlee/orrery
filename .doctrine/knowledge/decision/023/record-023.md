Decided in SL-004 design (inq-path, option A; user assent 2026-12-04).

The L1 value for a window's position is a lineage: a plain list, innermost first, from the window through each ancestor container to the root; nil when the window is absent (DEC-020). Each adjacent pair is (item, the container holding it), the pair a direction handler (DEC-022) takes. The nearest ancestor satisfying a predicate is a list search. One rebuild function replaces or removes one item on the lineage and rebuilds only the containers above it, keeping each one's weight in its parent. edit-container is re-expressed on these two, so update-container-of and update-child go away: one traversal mechanism.

Proposed names, open to change in drafting: lineage, replant.

Relies on every item occurring once in the tree (REQ-025 criterion 4 for windows; containers are fresh structs).

Rejected: a zipper (B). Performance aside, it carries the same information. What it adds is a stored cursor and addressing by position without identity. A stored cursor conflicts with ADR-004 §3 (the cell holds a plain tree value), §5 (derived focus, no stored pointers) and per-seat focus (DEC-008): a zipper has one cursor. A selection or a swap cursor (IDE-002) is held outside the tree, naming a window. The choice is reversible: the lineage is internal to tree.lisp behind the tree-<verb> edits.

Related direction (user, 2026-12-04): thread the focus history into directional move now, so handlers can choose landing places by recency (for example under the last focused stack window). Settled in inq-directional-move.