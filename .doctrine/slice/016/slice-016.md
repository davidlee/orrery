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

Settled in design inquiry, 2026-12-07 (DEC-180..DEC-187).

- **REQ-016 criterion 1:** toggling float keeps the window in the same context.
- **REQ-016 criterion 4:** a floating window keeps one remembered position and
  size, wherever it is shown.
- **State (DEC-180).** Floating is per occurrence: the cell holds floating
  entries `(window, marks)`. The box is per window, in fractions, behind
  `floating-box (cell window)` so per-occurrence boxes stay a cheap change.
- **Plan (DEC-181, DEC-185).** A pure `show-floating` step between `evaluate`
  and `show-zoom` appends floating entries after the tiles. The plan records
  its floating input, and `plan-current-p` compares it. Boxes may overhang
  down to a minimum visible margin. Placement classes (`:on-screen`,
  `:clipped`, `:off-screen`) are derived from the rect and the plan's area.
- **Geometry and look (DEC-184).** A box is a fraction of the padded area,
  placed through the leaf step. The first box lifts the tile in place with a
  small offset. Floats cast a two-rect 8% shadow through decorations below
  the window.
- **Focus (DEC-181).** Layered focus: directional focus and next/previous stay
  in the focused window's layer. `focus-other-layer` (`Super+Shift+v`) and a
  float toggle (`Super+v`).
- **Stacking (DEC-182).** Derived from per-cell focus recency. Render stacks
  tiles, tab bars, floats, then the selection outline.
- **Toggle (DEC-183).** Unfloating re-enters the tree through the shared
  placement policy, anchored on the most recent tiled window.
- **Zoom (DEC-186).** The zoom window is the most recent window with an entry.
  Marks live on the occurrence record and move with the toggle.
- **Membership and overlap (DEC-187).** `cell-windows` is the one membership
  function. The hit test takes the topmost entry. A drag on a float does
  nothing until slice B.
- **Records.** Amend ADR-005 and CPT-001 through a REV. Refine DEC-100. Amend
  the wording of DEC-095, DEC-096, DEC-018, DEC-128, DEC-137, DEC-145,
  REQ-038, and SPEC-002's "future work" line.

## Non-Goals

- Pointer move and resize of floating windows (REQ-016 criterion 2), keyboard
  move, resize and centre (CON-001), and whether a drag stores the clamped box.
  All in slice B (IMP-091).
- Dialogs and windows with a parent floating by default (REQ-016 criterion 3),
  and initial placement from `dimensions_hint`, in slice B.
- The camera half of IMP-052 (REQ-013).
- A stored stacking order or keep-on-top; per-occurrence boxes (both are
  affordable later).
- Sticky and pinned windows (IDE-017), and scratchpads (IDE-015).

## Affected surface (coarse)

- `src/model/plan.lisp`: show-floating, placement classes, hit test, zoom window, render stacking
- `src/model/neighbour.lisp`: on-screen filter, overlapping rects
- `src/model/geometry.lisp`: conversion between a fraction and a rect
- `src/model/chrome.lisp`: shadows; `src/wm/chrome.lisp`: decorations below, split screen-chrome raise
- `src/wm/cell.lisp`, `src/wm/wm.lisp`, `src/wm/context.lisp`: floating layer,
  stacking, toggle wiring
- `src/commands/commands.lisp`, `src/session/command-table.lisp`: the toggle
  command and its binding
- `t/`: plan, neighbour, cell and zoom tests; fixtures under `t/fixtures/`
  (STD-003)

## Risks, assumptions, open questions

The conflict over where floating state lives, directional focus among
overlapping rects, and the re-entry point were settled in design (DEC-180,
DEC-181, DEC-183). What remains:

- **The plan change spreads.** About 15 `src/` sites and 20 test files read
  placements. Mitigation: the placement struct is unchanged (DEC-185), so the
  new plan slot goes through `plan-with` only.
- **SL-015 also refines DEC-100**, for window attributes. Whichever lands
  second words its refinement to fit the first.
- **Assumption:** river accepts positions outside the output, stacks with
  `place_top`, and offers `get_decoration_below` (river-window-management-v1).
  This is not yet exercised by orrery for the decoration request.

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
