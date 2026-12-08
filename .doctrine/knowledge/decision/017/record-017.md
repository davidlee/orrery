# DEC-017: Tiled resize is by keys and by pointer drag

Tiled windows resize by keys and, since SL-012, by pointer drag.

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
- Pointer drag (tier T2 of `docs/GLIVER-VS-ARGEN.md` §5.12): Super+right-drag
  runs `drag-resize`, a drag session that moves the grabbed window's nearest
  edges through `tree-move-edge` on each pointer motion, pixels divided by the
  extent of the container that owns the edge (DEC-120, DEC-123). Built by
  SL-012.
- There is no manual free-rectangle mode for tiled windows: free rectangles
  exist only on the floating layer (ADR-004 §7).
- Tier T3, a manual free-rectangle mode for tiled windows, is not planned.

Rationale: generic weight editing made T2 an addition without a model change;
the drag only edits the tree's parameters between evaluations.

## Amended (SL-012 reconcile, 2026-12-07; RV-064 F-8)

Was: "Tiled resize is by keys in v1; pointer drag on tiled windows is
deferred" (REQ-016 asks for pointer resize of floating windows only). IMP-054
re-priced the deferral; SL-012 built T2. The edge-move definition,
`*minimum-share*` and the grow/shrink keys stand. User assent at reconcile,
2026-12-07.
## Note (2026-12-08, SL-019 reconcile, REV-024; user reply "approved")

master-stack's divider edges are the ones facing the master: the master's `:left` or `:right` towards a column that holds a window, and a column window's inner edge. When centred, one move shifts both dividers, so the side columns stay equal.
