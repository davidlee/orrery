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
- **IMP-052** (context only; not fulfilled here): a placement distinguishes on
  screen, clipped and off screen. Its proposal that the plan records its area
  is already built (DEC-133). A floating rect can extend past the usable area,
  but the clamp (DEC-185) keeps part of every float inside it, so the classes
  have no reader in this slice. DEC-192 leaves them, and the `plan-neighbour`
  filter, to scrolling (REQ-013).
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

Settled in design inquiry, 2026-12-07 (DEC-180..DEC-192).

- **REQ-016 criterion 1:** toggling float keeps the window in the same context.
- **REQ-016 criterion 4:** a floating window keeps a remembered position and
  size: one per window for now, read and written by cell and window. The
  intended direction is one per occurrence (REV-018, IMP-094).
- **State (DEC-180, DEC-189).** Floating is per occurrence: the cell holds a
  list of floating entries. An entry is a tree `child` whose item is a window
  (a container later, IMP-093). The box is per window, in fractions, behind
  `floating-box (cell window)` so per-occurrence boxes stay a cheap change.
- **Plan (DEC-181, DEC-185, DEC-189, DEC-192).** A pure `show-floating` step
  between `evaluate` and `show-zoom` appends floating entries after the tiles,
  placing each item through the step `evaluate` uses. The plan records its
  floating input, and `plan-current-p` compares it. Boxes may overhang down to
  a minimum visible margin, clamped at placement. No placement classes.
- **Geometry and look (DEC-184).** A box is a fraction of the padded area,
  placed through the leaf step. The first box lifts the tile in place with a
  small offset. Floats cast a two-rect 8% shadow through decorations below
  the window.
- **Focus (DEC-181).** Layered focus: directional focus and next/previous stay
  in the focused window's layer. `focus-other-layer` (`Super+Shift+v`) and a
  float toggle (`Super+v`).
- **Other commands (DEC-188).** `focus-last` and `switch-window` cross layers.
  Next/previous among floats follow the floating list's stored order. Every
  tree-edit command does nothing while a float has the focus; `swap-last`
  does nothing unless both windows are tiles (IMP-092).
- **Stacking (DEC-182).** Derived from per-cell focus recency. Render stacks
  tiles, tab bars, floats, then the selection outline.
- **Toggle and placement (DEC-183, DEC-190).** Unfloating re-enters the tree
  through the shared placement policy. Adopt, attach and unfloat all anchor on
  the cell's most recently focused tiled window, and a split hint applies when
  its target is that anchor.
- **Zoom (DEC-186, DEC-189).** The zoom window is the most recent window with
  an entry. Marks live on the occurrence's `child` and move with it on a
  toggle.
- **Client state (DEC-191).** A float is still told it is tiled, so it fills
  its box.
- **Membership and overlap (DEC-187).** `cell-windows` is the one membership
  function. The hit test takes the topmost entry. A drag on a float does
  nothing until slice B.
- **Records.** Amend ADR-004 (§4, the hint rule; §7 and its diagram, which
  put floating boxes on the cell), ADR-005 (with the shared-box exception)
  and CPT-001 through a REV. Refine DEC-100. Amend the wording of DEC-025,
  DEC-095, DEC-096, DEC-128, DEC-137, DEC-145, REQ-038, and SPEC-002's
  "future work" line. The design's § Code impact holds the full list. DEC-018 is not amended (DEC-192).

## Non-Goals

- Pointer move and resize of floating windows (REQ-016 criterion 2), keyboard
  move, resize and centre (CON-001), and whether a drag stores the clamped box.
  All in slice B (IMP-091).
- Dialogs and windows with a parent floating by default (REQ-016 criterion 3),
  and initial placement from `dimensions_hint`, in slice B.
- A stored stacking order or keep-on-top; per-occurrence boxes (both are
  affordable later).
- Sticky and pinned windows (IDE-017), and scratchpads (IDE-015).
- Placement classes and the `plan-neighbour` off-screen filter (IMP-052,
  REQ-013).
- Floating containers (IMP-093); `swap-last` involving a float (IMP-092).
- Clearing the tiled state on a float (slice B, IMP-091).

## Affected surface (coarse)

- `src/model/plan.lisp`: show-floating, item placement shared with evaluate, clamp, hit test, zoom window, render stacking
- `src/model/neighbour.lisp`: `plan-neighbour` keeps to the starting window's layer
- `src/model/geometry.lisp`: conversion between a fraction and a rect
- `src/model/chrome.lisp`: shadows; `src/wm/chrome.lisp`: decorations below, split screen-chrome raise
- `src/wm/cell.lisp`, `src/wm/wm.lisp`, `src/wm/context.lisp`: floating layer,
  stacking, toggle wiring
- `src/model/style.lisp`: three float style values, carried by `style-with`
- `src/model/drag.lisp`, `src/wm/drag.lisp`: drags refuse floats; liveness
  passes the floating input
- `src/commands/commands.lisp`: the two commands and their default bindings
- The design's § Code impact is the full index
- `t/`: plan, neighbour, cell and zoom tests; fixtures under `t/fixtures/`
  (STD-003)

## Risks, assumptions, open questions

The conflict over where floating state lives, directional focus among
overlapping rects, and the re-entry point were settled in design (DEC-180,
DEC-181, DEC-183). What remains:

- **The plan change spreads.** About 15 `src/` sites and 20 test files read
  placements. Mitigation: the placement struct is unchanged (DEC-185), so the
  new plan slot goes through `plan-with` only.
- **Size.** The slice was split from a 7–9 phase whole, and this half is
  itself estimated at 6–8 phases (agent's estimate, 2026-12-07). The shadows
  (DEC-184) are the most separable part if the plan needs to shed work.
- **SL-015 also refines DEC-100**, for window attributes. Whichever lands
  second words its refinement to fit the first.
- **Assumption:** river accepts positions outside the output, stacks with
  `place_top`, and offers `get_decoration_below` (river-window-management-v1).
  The protocol text confirms all three (`set_position` takes negative
  coordinates; decorations below sit lowest in the window's z-order; checked
  2026-12-07 in `~/.local/src/river/protocol/`). orrery calls only
  `get_decoration_above` today, so the below request is unexercised at runtime.

## Verification / closure intent

- Pure tests for converting a fraction to a rect, for floating entries in the
  evaluator, for the clamp, and for `plan-neighbour` with floating
  entries (memory: pure tests, skinny end-to-end).
- Headless session tests: toggle keeps the context; the box is remembered
  across toggles, context switches and output resize; floating windows stack
  above the tiles.
- Default-perturbation run green (POL-002); zero compiler warnings (POL-001).
- ADR-004 and ADR-005 amended through a REV; REQ-038 wording updated where the slice
  settles it; IMP-053 resolved. IMP-052 is untouched.

## Summary

The first of two floating slices. It adds the model, the plan and the toggle.
Slice B adds pointer interaction and default floating for dialogs.

## Follow-Ups

- Slice B, floating interaction: REQ-016 criteria 2 and 3.
- IMP-052 whole: placement classes, camera and viewport for scrolling
  (REQ-013).
- IMP-092 (`swap-last` with floats and zoom), IMP-093 (floating containers).
