# DEC-017: Tiled resize is by keys in v1; pointer drag on tiled windows is deferred

Tiled resize is by keys in v1. Pointer drag on tiled windows is deferred,
not rejected.

- Resize is an edge move (CON-001): `(tree-move-edge tree window edge
  delta)` moves one edge (`:left`, `:right`, `:top`, `:bottom`) of a
  window's tile by `delta`, a fraction of the container's extent. The rule's
  `move-edge` handler decides what changes (ADR-004 §2): by default, weight
  is traded with the sibling that shares the edge on the rule's axis;
  `master-stack` moves its `:ratio` divider (the master's `:right` edge, a
  stack window's `:left` edge) and trades weight within the stack (`:top`,
  `:bottom`); `overlay` does nothing. Each side keeps at least
  `*minimum-share*` (1/20). The key commands `grow-*` and `shrink-*` move an
  edge by `*resize-step*` (1/20).
- There is no manual free-rectangle mode for tiled windows: free rectangles
  exist only on the floating layer (ADR-004 §7).
- Pointer drag on a tiled window is tier T2 of `docs/GLIVER-VS-ARGEN.md`
  §5.12: a drag session that edits layout parameters. It is a later
  addition.
- Tier T3, a manual free-rectangle mode for tiled windows, is not planned.

Rationale: REQ-016 asks for pointer resize of floating windows only, and
generic weight editing makes T2 an addition without a model change.
