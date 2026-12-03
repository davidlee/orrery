# DEC-017: Tiled resize is by keys in v1; pointer drag on tiled windows is deferred

Tiled resize is by keys in v1. Pointer drag on tiled windows is deferred,
not rejected.

- Resize edits sibling weights, or, for a rule whose size is a parameter
  (e.g. a master ratio), that parameter through the rule's resize handler
  (ADR-004 §2).
- There is no manual free-rectangle mode for tiled windows: free rectangles
  exist only on the floating layer (ADR-004 §7).
- Pointer drag on a tiled window is tier T2 of `docs/GLIVER-VS-ARGEN.md`
  §5.12: a drag session that edits layout parameters. It is a later
  addition.
- Tier T3, a manual free-rectangle mode for tiled windows, is not planned.

Rationale: REQ-016 asks for pointer resize of floating windows only, and
generic weight editing makes T2 an addition without a model change.
