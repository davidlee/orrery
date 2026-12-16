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
each `op_delta` (DEC-120, DEC-123). A pointer drag on a strip divider needs
a policy before that path can engage `run-h`.

## Sketch (agreed 2026-12-16)

No new chrome and no new binding: the existing `Super+MouseRight` drag-resize
(DEC-125) works on strip columns, using the same 3x3 edge grid as every
other resize.

- **Drop DEC-311's gate.** `pointer-resizable-p` no longer excludes `run-h`,
  so `resize-edges` and `resize-tree` reach `run-move-edge` through the same
  climb as other owners. On a column: the right third grabs `:right`
  (self-resize that column), the left third grabs `:left` (trade with the
  previous column; no-op on the first), a middle press picks the nearest
  edge. Floors are `run-move-edge`'s own (`*minimum-share*`, DEC-308).
- **Nested splits keep precedence.** A `share-h` or `share-v` inside a column
  still owns the edges it faces; the existing nested-corner test keeps
  passing. A vertical edge the strip cannot answer (`:top` / `:bottom`) falls
  back to the opposite edge; a grab with no eligible edge starts no drag, as
  now.
- **Delta units already line up.** `owner-extent` for the `run-h` root is the
  padded viewport width, which is what `run-move-edge` takes its fraction of.
- **Code.** `src/model/drag.lisp` only — the eligibility predicate and its
  docstrings; `src/model/resize.lisp` already has the handlers.
- **Tests.** Replace the DEC-311 negative tests (`t/drag.lisp`:
  `a-strip-tile-has-no-pointer-edge`, `a-drag-never-asks-a-strips-handler`,
  `a-replayed-edge-never-moves-a-column`; `t/drag-session.lisp`:
  `a-resize-drag-does-not-start-on-a-column-of-a-strip`) with positive
  strip-drag tests: self-resize on the right, trade on the left, first
  column no-op, floor limits, nested split precedence, replay from the start
  tree, and a session-level drag on a strip column.
- **Docs and governance.** `docs/layout.md` scrolling section notes the
  drag; supersede DEC-311's gate with a decision recorded at implementation;
  update SPEC-002's pointer-resize paragraph ("a pointer drag passes over a
  strip").

## References

- IMP-160 — parent card: per-column width, presets, run-axis resize
  (model and primitives landed by SL-034).
- DEC-311 — gates `run-h` out of pointer resize; this card supersedes it.
- DEC-308, DEC-309, DEC-123, DEC-120, DEC-125 — resize floors, selection
  edges, grid edge picking, drag slot and replay, the drag-resize binding.
- RFC-006 — scrolling layout programme.

## Done (2026-12-16)

DEC-323 supersedes DEC-311's gate. A pointer resize now asks `run-h` on the
same climb as every other owner; the gate and its eligibility parameter are
gone from `drag.lisp`, `resize.lisp` and `tree.lisp` (`climb-answer-if` folded
back into `climb-answer`). Unchanged: `run-move-edge`, the grid, the fallback
and the replay. Tests: eight `drag-value` tests and one `drag-session` test
cover the right edge (alone, floored), the left edge (trade both ways), the
first column's no-op, replay from the start tree, a split inside a column
(its own edges, a drag that moves it alone, a corner that moves it and the
column), a row whose outer edge falls through to the strip, and a live
session drag on a column. Docs: `docs/layout.md` Resizing; SPEC-006 grab
paragraph and decisions list; SPEC-002 edge-resize paragraph. `just test`,
`just lint` (0 warnings) and `just integration` green.
- SL-034 — the slice that landed the primitives.
