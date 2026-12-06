# Floating core: per-window fractional boxes above the tiles, published in the plan

## Context

PRD-001 REQ-016 requires floating windows: toggled between tiled and floating,
shown above the tiles, moved and resized with the pointer. Nothing floats
today. The work was sized on 2026-12-07 at 7–9 phases with about six open
design questions, so it was split in two along REQ-016's acceptance criteria.
This slice is the first half (slice A, *core*). Slice B, *interaction*, adds
pointer move and resize and makes dialogs float by default.

Three backlog items feed this slice:

- **IMP-053**: store the floating box as fractions of the usable area, not as
  pixels, so its geometry is a pure function of
  `(fraction, usable area, gap, border)` and needs no repair pass after an
  output resize, strut change or scale change. Publish floating rects in the
  plan, so the plan's window entries stay the one place anyone reads a
  window's rect (CPT-004).
- **IMP-052** (only the parts floating needs): a placement distinguishes on
  screen, clipped and off screen. Today a placement is `(rect visible-p)`.
  (IMP-052's other proposal, that the plan records its area, is already built:
  DEC-133. Research found that clamped boxes may remove this need entirely;
  see `research/research.md`.) A floating rect belongs to
  the window, not to a tile, so it can extend past the usable area.
  `plan-neighbour`, the directional-focus query, must filter on on-screen
  rather than `visible-p` (DEC-018).
- **QUE-004** (answered 2026-12-03): one floating box per window, in fractions,
  wherever the window is shown.

Code that already exists and should be reused rather than duplicated:

- Fullscreen and maximised (SL-013) store a per-window mark and merge a
  per-window override into the plan (`occurrence-zoom`, `show-zoom` in
  `src/model/plan.lisp`). Floating boxes have the same shape.
- `evaluate` (`src/model/plan.lisp`) is pure in
  `(tree area history style)`. `replan` and `evaluate-cell`
  (`src/wm/cell.lisp`) feed it.
- Stacking: the WM already calls `river-node-v1-place-top`
  (`src/wm/wm.lisp`, `src/wm/chrome.lisp`).

## Scope & Objectives

- **REQ-016 criterion 1:** toggling float keeps the window in the same context.
- **REQ-016 criterion 4:** a floating window keeps one remembered position and
  size, wherever it is shown.
- A float toggle command. It moves a window from the tree to the cell's
  floating layer and back, and it chooses where the window re-enters the tree.
- A per-window floating box stored as fractions of the usable area. The first
  box is a default (for example, centred at the client's size). Slice B
  refines initial placement.
- Evaluation produces floating window entries in the plan, from
  `(boxes, area, style)`, as a pure step after `evaluate` (the `show-zoom`
  precedent, DEC-145). The guard `plan-current-p` covers the boxes. Placement
  classes only if the design keeps them.
- Membership widens from "a leaf of the cell's tree" to "a leaf or a floating
  entry" (DEC-100's stated consequence for DEC-096), along with orphans, reap,
  the mark walk and the history invariant (DEC-095).
- Overlap: the hit test prefers floating windows (DEC-128's revisit), and a
  drag that starts on a floating window does nothing until slice B.
- Render and stacking: floating windows sit above the tiles, focus raises a
  floating window, and chrome rings draw around floating windows.
- Keyboard focus reaches floating windows: directional focus works across
  floating and tiled entries, and off-screen entries are excluded.
- Fullscreen and maximised work on a floating window.
- A window shown in several contexts follows the per-window box rule.
- Amend ADR-005 (and DEC-100 if needed) through a revision (REV) so that the
  records agree on where floating state lives.

## Non-Goals

- Pointer move and resize of floating windows (REQ-016 criterion 2), in slice B.
- Dialogs and windows with a parent floating by default (REQ-016 criterion 3),
  in slice B.
- Initial placement from `dimensions_hint` or centred on the parent, in slice B.
- Keyboard commands that move or resize a floating box. These are a candidate
  for slice B or a backlog item, and the design decides which.
- The scrolling half of IMP-052: a camera or viewport that moves to reveal an
  off-screen child (REQ-013). Only the plan vocabulary is in scope here.
- Hit-testing floating windows for click-to-focus (IMP-041), unless the plan
  change makes it free. The design decides.
- Sticky and pinned windows (IDE-017), and scratchpads (IDE-015).

## Affected surface (coarse)

- `src/model/plan.lisp`: plan area, placement states, merging floating entries
- `src/model/neighbour.lisp`: on-screen filter, overlapping rects
- `src/model/geometry.lisp`: conversion between a fraction and a rect
- `src/model/chrome.lisp`: rings for floating entries
- `src/wm/cell.lisp`, `src/wm/wm.lisp`, `src/wm/context.lisp`: floating layer,
  stacking, toggle wiring
- `src/commands/commands.lisp`, `src/session/command-table.lisp`: the toggle
  command and its binding
- `t/`: plan, neighbour, cell and zoom tests; fixtures under `t/fixtures/`
  (STD-003)

## Risks, assumptions, open questions

- **Conflicting records on where floating state lives (resolve in design):**
  - ADR-005 §cell: a cell owns "its floating boxes".
  - DEC-100 (2026-12-05): state that can differ between contexts lives on the
    occurrence's record, which is "the cell's floating entry" for a floating
    window. The window struct holds only what river reports.
  - QUE-004 and REQ-016 criterion 4: one box per window.

  A consistent reading: *whether a window floats* is per-occurrence and lives
  on the cell's floating entry, and *the box* is per-window. That means the
  per-window box lives in WM state keyed by window, not on the window struct,
  or DEC-100 is refined the way SL-015 is refining it. The design settles this
  and amends ADR-005.
- **Directional focus among overlapping rects.** `plan-neighbour` assumes the
  tiles do not overlap. Floating rects overlap the tiles and each other.
- **Re-entry point.** When a window returns to the tree, where does it go: its
  old position, the insertion hint, or after the focused window?
- **Plan shape change spreads.** About 15 sites in `src/` read `visible-p` or
  the placement rect, and about 20 test files touch the plan. Keep the
  placement change small, or change it behind accessors.
- **REQ-038** ("one entry per window in the tree") is worded for the tree
  alone. It needs an amendment to cover floating entries.
- **Assumption:** river accepts positions outside the output and stacks with
  `place_top` and `place_above` (river-window-management-v1).

## Verification / closure intent

- Pure tests for converting a fraction to a rect, for floating entries in the
  evaluator, for placement classes, and for `plan-neighbour` with floating
  entries (memory: pure tests, skinny end-to-end).
- Headless session tests: toggle keeps the context; the box is remembered
  across toggles, context switches and output resize; floating windows stack
  above the tiles.
- Default-perturbation run green (POL-002); zero compiler warnings (POL-001).
- ADR-005 amended through a REV; DEC-018 and REQ-038 wording updated where the
  slice settles them; IMP-053 resolved; IMP-052 narrowed to its scrolling
  remainder.

## Summary

The first of two floating slices. It adds the model, the plan and the toggle.
Slice B adds pointer interaction and default floating for dialogs.

## Follow-Ups

- Slice B, floating interaction: REQ-016 criteria 2 and 3.
- IMP-052's remainder: camera and viewport for scrolling (REQ-013).
