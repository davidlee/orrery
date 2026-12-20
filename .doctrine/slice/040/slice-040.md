# Pointer drags on umbriel's model (RFC-007): the drop model

The core of `RFC-007`'s outcome, as a full slice: design run, adversarial review,
plan. Opened 2026-12-18 for RFC-003's R6 as a prototype run; rescoped twice the same
day (see "History"). The feel half follows in `IMP-185`.

## User Impact

Pointer drags arrange windows, rather than only swapping tiles and moving floats:

- `Super+Left` on a tile moves it: dropped beside the window under the pointer, on
  the nearest edge, or beside that window's container through a thin band along a
  shared edge, or into a tab group through a title bar or tab.
- A plain drag of a title bar, tab or folded strip does the same for that window.
- Alt held at the drop swaps instead, whatever is carried: a whole float swaps as one
  (DEC-371); the hint shows which the drop will do. `Super+Alt+MouseLeft` starts a
  drag that swaps from its first step (DEC-378).
- `Super+MouseRight`, pressed during a move, switches the destination between tiled
  and floating (DEC-379).
- A tile dropped on a plain float joins it as a floating container.
- While carried, the grabbed window or float is outlined, and one hint rectangle,
  coloured by operation, shows where it will land; where a drop would be refused
  there is no hint rectangle (DEC-381). The cursor is unchanged (DEC-368).
- A tile dropped as a float takes the size it would float at by toggle, placed at
  the pointer (DEC-390).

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

The RFC-007 model, within one cell. The risk is correctness in orrery's model
(two tree writers, floating containers, liveness), not feel: umbriel's model is
the user's lived baseline.

1. **The drop proposal**: one function from the drag, the plan as drawn, the pointer
   and the held modifiers to the operation the drop would make (target, side or
   band, tab join, swap, float) and the box it gives. It is computed after ARRANGE
   against the plan the render draws and stored on the drag; the hint draws the
   stored proposal and the drop applies it, so the hint is the outcome (DEC-128's
   principle, DEC-372, DEC-387).
2. **Move-and-insert** of one window: nearest edge, the container band, bars as tab
   joins; across the cell's trees (tiled, floating containers, a plain float joined
   keeping its box); R7 when a floating container empties to one.
3. **Floats**: `Super+Left` on any window of a float moves the whole float.
4. **Bars**: a plain drag of any title, tab or folded strip starts a move past the
   threshold; clicks below it unchanged. Includes the test that presses a bar inside
   a float (RV-247 F-9). A `wl_pointer` per seat on orrery's chrome surfaces records
   left-button presses; a bar press takes a hold only when it matches one, so touch
   and other buttons stay clicks and start no pointer op (DEC-376).
5. **Swap on Alt**, read live through `modifiers_update`; Alt OR-ed into the one
   mask `reconcile-xkb-seats` computes while a move runs (DEC-377, agreed with
   SL-041); `Super+Alt+MouseLeft` bound (DEC-378).
6. **Tiled ↔ floating** destination on `Super+MouseRight` during a move (DEC-379);
   a tile floated by drag sized by the toggle's rule (DEC-390).
7. **The hint**, plain: the grabbed item's outline and one outline at the proposed
   box in its operation's colour, drawn from the stored proposal (DEC-381).
8. **Liveness**: what a move-and-insert drag needs to stay live, and what ends it;
   a carry that can place among tiles holds scrolling strips at rest (DEC-389).

Tunables (band width, threshold, hint colours and width) are exposed as parameters,
with SL-040's defaults (DEC-384), for IMP-185 to tune.

Decisions of the design run: DEC-368, DEC-371, DEC-372, DEC-374..379, DEC-381,
DEC-384, DEC-387, DEC-389, DEC-390.

## Non-Goals

- Feel (`IMP-185`): the hint's appearance, colours as style keys, band width and
  threshold values, cursor shapes (`IMP-066`).
- Drops into another tier (pad, pin) or onto another output: refused (RFC-007 Q4).
- The scrolling strip beyond the shared rule: `IMP-184`.
- RFC-003 R1 (`group-*` between floats): stays with `IMP-093`.
- Key twins: existing commands, `SL-041`'s reach keys, `IDE-036`'s clipboard; none
  built here.
- Resize: `Super+MouseRight` drags unchanged.
- Cursor shapes (`wp_cursor_shape`): `IMP-066`; REQ-069's cursor criterion stays
  pending (DEC-368).

## Summary

Built as scoped, in eight phases. A drag carries a window or a whole float; the drop
proposal computed after each ARRANGE is both what the hint draws and what the release
applies. RV-266 is the audit, REV-048 the governance change. REQ-069 waits for its
cursor criterion (IMP-066).

## Follow-Ups

- `IMP-185`: the feel half, maybe a prototype run, after this lands.
- PRD-001 already revised to RFC-007 (REV-045: REQ-069, REQ-016); this slice
  implements REQ-069 and REQ-016's criterion 2.
- Records revised when this lands: DEC-120, DEC-122, DEC-124, DEC-125, DEC-127,
  DEC-128, DEC-339, DEC-352, IMP-109, RFC-003 R6; IMP-088 resolved (DEC-375);
  RSK-012 closed as refuted (river queues input while a manage sequence is pending;
  DEC-376); REQ-069 and IMP-066 noted for the pending cursor criterion.

## History

- 2026-12-18: opened for R6 as a prototype run; research showed the drag model under
  R6 was in question; the user moved R6 to `RFC-007` and settled the model there.
  Parked, then rescoped to build RFC-007's outcome as a prototype run.
- 2026-12-18, later: the user made it a full slice for the core ("1. with the follow
  up maybe a prototype"): the risk is correctness, which design and adversarial review
  serve; the feel half went to `IMP-185`.
