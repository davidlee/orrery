# ISS-045: Pointer resize of a strip column ends when the camera scrolls

Raised as RV-208 F-1 (major, open), in the code review of IMP-168. It is on
`main` and `stable`.

## Symptom

Widen a column of a scrolling strip with `Super+MouseRight` until its edge
passes the edge of the screen. The camera scrolls, and the drag ends while the
button is still held.

Reproduced by the review (not run again for this card): WM 1000x600, form
`(run-h () (a 1 1/2) (b 1 1/2))`, grab `b` at `(950 . 300)`, one step of +100 px.
`b` grows from 500 to 600, then `:op-end` is sent and the seat's drag is
`:ending`.

## Cause

1. The press focuses the grabbed window, and the camera follows the focused tile
   (`show-camera`, `src/model/plan.lisp`).
2. The step widens that tile past the viewport, so `arrange` stores a new camera.
3. `settle-drags` runs next. `drag-live-p` (`src/model/drag.lisp`) wants the
   cell's camera to equal the one in the drag's plan, so it ends the drag.

From reading the code, not reproduced: narrowing can do it too. `camera-within`
stops the camera at the strip's ends, so a strip seen from its far end scrolls
back as it gets shorter.

Before IMP-168 no pointer resize reached a strip's columns, so a resize could not
move the camera.

## Fix

Decided by the user, 2026-12-16: a resize ignores the camera. Leave it out of a
resize's liveness check in `drag-live-p`. Each step is computed from the grab's
plan and the total motion, so it does not read the current camera.

- A swap keeps the check: it hit-tests tiles where the user saw them.
- Accepted: the camera still scrolls during the drag, so the edge can slip from
  under the pointer. Not chosen: holding the camera still while a resize runs.
- SPEC-006 § Liveness lists the camera among what a resize depends on, and
  changes with this. RV-208 F-1 is then answered.

## Tests

- `drag-live-p`, pure: a changed camera leaves a resize live and ends a swap.
- One session test: the reproduction above, with the drag still running after the
  step and a second step still acting. The present strip session test cannot see
  this: its strip never scrolls, and it does not ask whether the drag is live.

## Meets SL-035

SL-035 (layer visibility, design locked) changes the focus-history comparison in
the same function, `drag-live-p`, and says the rest of `plan-current-p` applies
as before. Fix this first, so that it builds on the result.
