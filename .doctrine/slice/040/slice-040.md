# Pointer drags on umbriel's model (RFC-007), as a prototype

A prototype run (`PROTOTYPE.md`) for `RFC-007`'s outcome. Opened 2026-12-18 for
RFC-003's R6 (swap-drag inside a floating container); rescoped the same day, when
R6 moved into RFC-007 (see "History" below). The design (`design.md`) and the plan
(`plan.md`) are written by hand: no design run, no phase sheets, no criteria ids.

## User Impact

Pointer drags arrange windows, rather than only swapping tiles and moving floats:

- `Super+Left` on a tile moves it: dropped beside the window under the pointer, on
  the nearest edge, or beside that window's container through a thin band along a
  shared edge, or into a tab group through a title bar or tab.
- A plain drag of a title bar, tab or folded strip does the same for that window.
- Alt held at the drop swaps instead; the hint shows which the drop will do.
- `Super+Right`, pressed during a move, switches the destination between tiled and
  floating.
- A tile dropped on a plain float joins it as a floating container.
- One hint rectangle shows where the window will land, coloured by operation; the
  cursor shows `grabbing`, the resize arrows, or `no-drop`.

## Context

`RFC-007` § Outcome is the agreed model (Q1–Q10, the user, 2026-12-18), with its
prior art in `rfc-007-prior-art.md`. The terrain, read for R6 before the rescope:

- Drag kinds `:swap :resize :move :grow` (`src/model/drag.lisp`); `site-drag` picks
  the kind by the layer under the pointer (`src/wm/drag.lisp:104`).
- A swap is tiles-only throughout: `drag-target` (tiled layer), `drag-live-p`,
  `same-tiles-p`, `tier-chrome` (drag passed to the tiled tier only,
  `src/wm/wm.lisp:818`), `drag-finish` (`edit-tree` + `tree-swap-items`).
- Insertion: `tree-insert … (:beside target side)` through the container's
  `:beside` handler (`src/model/tree.lisp:664`).
- Bars: `press-bar-region` grabs below the threshold only for a float's bar
  (`src/wm/seat.lisp:321`); a folded floating container's strip fails at
  `(eq pressed window)` (`src/wm/drag.lisp:150`).
- Modifiers: `modifiers_watch` / `modifiers_update` already bound for modes
  (`src/wm/mode.lisp`, mask at `src/wm/bindings.lisp:210`).
- Cursor: river shows the WM's `wl_pointer` shape during an op; no
  `wp_cursor_shape` bound (`IMP-066`).

## Scope & Objectives

The RFC-007 model, within one cell:

1. **Move-and-insert** for one window: drop target by nearest edge, the container
   band, and bars as tab joins; across the cell's trees (tiled, floating containers,
   a plain float joined keeping its box); R7 when a floating container empties to one.
2. **Floats**: `Super+Left` on any window of a float moves the whole float.
3. **Bars**: a plain drag of any title, tab or folded strip starts a move past the
   threshold; clicks below it unchanged. Includes the test that presses a bar inside a
   float (RV-247 F-9).
4. **Swap on Alt**, read live through `modifiers_update`.
5. **Tiled ↔ floating** destination on `Super+Right` during a move.
6. **Feedback**: the hint rectangle, its colours as style keys; cursor shapes
   (`IMP-066`).

The run may land these in steps and stop early; what it does not reach stays on the
cards it serves.

## Non-Goals

- Drops into another tier (pad, pin) or onto another output: refused (RFC-007 Q4).
- The scrolling strip beyond the shared rule: `IMP-184`.
- RFC-003 R1 (`group-*` between floats): stays with `IMP-093`.
- Key twins: existing commands, `SL-041`'s reach keys, `IDE-036`'s clipboard; none
  built here.
- Resize: `Super+Right` drags unchanged.

## Summary

To be written as the run goes (`notes.md`).

## Follow-Ups

- PRD-001's "Pointer" prose and FR-016 are revised to RFC-007 before the build.
- Records revised when this lands: DEC-122, DEC-124, DEC-125, IMP-109, RFC-003 R6,
  DEC-352.

## History

- 2026-12-18: opened for R6 as a prototype run; research showed the drag model under
  R6 was in question; the user moved R6 to `RFC-007` and settled the model there.
  Parked, then rescoped to build RFC-007's outcome, still as a prototype run.
