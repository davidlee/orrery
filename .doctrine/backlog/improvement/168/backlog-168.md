# IMP-168: Scrolling column resize by pointer: a divider drag self-resizes or trades width

## Context

SL-034 landed the scrolling column-width model and both resize primitives
(`run-move-edge`: `:right` self-resizes the column, `:left` trades width with
the previous sibling), but explicitly excluded pointer use: SL-034's
Non-Goals name "Pointer-driven strip width changes, a dedicated divider
interaction, and a new mouse binding". DEC-311 gates `run-h` out of pointer
resize for that slice — it is skipped as an edge owner during edge probing,
opposite-edge fallback, and replay — and defers the strip pointer interaction
policy to this "mouse-divider follow-up". SL-034's Follow-Ups names it in
prose; this card is its home.

Existing pointer resize (`src/model/drag.lisp`) probes `move-edge` at delta
zero against the pressed plan and replays edits against that start tree on
each `op_delta` (DEC-120, DEC-123). A pointer drag on a strip divider
needs a policy before that path can engage `run-h`.

## What it needs

- **Which primitive each divider press grabs.** IMP-160 records umbriel's
  model: grabbing the left column's end edge self-resizes that column;
  grabbing the right column's start edge trades width between the pair. One
  divider therefore exposes both (DEC-123's 3x3 edge grid, or a dedicated
  hit target).
- **A hit target for the divider.** The gap between columns, the shared edge,
  or both; `*minimum-share*` limits still apply (DEC-308).
- **Replay.** Lift the DEC-311 `run-h` exclusion in `drag.lisp` while keeping
  other eligible owners, including a nested split, and the full-lineage
  replant.
- **Wiring.** Whether an existing binding (`Super+MouseRight` drag-resize,
  DEC-125) serves the strip or a dedicated divider binding is added; no new
  default binding was named by SL-034's Non-Goals.

## Open questions

- Is the divider interaction the same gesture as tiled resize, or a distinct
  affordance (a grip drawn between columns)?
- Does a divider drag move the camera too, or only column widths?

## References

- IMP-160 — parent card: per-column width, presets, run-axis resize
  (model and primitives landed by SL-034).
- DEC-311 — gates `run-h` out of pointer resize; defers this policy here.
- DEC-308, DEC-309, DEC-123, DEC-120 — resize floors, selection edges, grid
  edge picking, drag slot and replay.
- RFC-006 — scrolling layout programme.
- SL-034 — the slice that landed the primitives.
