# DEC-018: Directional focus reads the plan; directional move follows the rule's axis

Two operations, both reading the plan (ADR-004 §6).

*Directional focus.* A pure function

```
(plan, current window, direction) -> window
```

using gliver's algorithm (`docs/GLIVER-VS-ARGEN.md` §5.10): take the candidates
whose centre lies beyond mine in that direction. Prefer those whose near
edge is at or past my far edge (the strict pass); if there are none, accept
diagonal neighbours. Pick the nearest by squared centre distance. Offscreen
plan entries are excluded.

*Directional move.* If the parent's rule declares the matching axis, the
window moves one place within the parent. Otherwise it moves out to the
nearest ancestor whose rule declares that axis, beside the subtree it left
(i3 behaviour). Under a rule with no axis, move is next/previous in order,
ADR-004's stated fallback.

Shapes REQ-014.


Amended (SL-004, 2026-12-04; REV-004): directional move is answered by the rule's direction handlers (DEC-022, DEC-024), not by the axis alone: step within the container, else enter a container neighbour one level, else climb to the first ancestor with a place beside the subtree. The axis drives the default handlers. The next/previous order fallback applies when a rule declares neither an axis nor a direction handler (for example `overlay`). Directional focus evaluates a fresh plan when it runs, not the stored one (DEC-032).

## Note (2026-12-08, SL-020 reconcile, REV-025; user reply "agreed")

"Offscreen plan entries are excluded" has a scrolling reading: on a `run-h` root, a column the camera moves off screen stays `visible-p`, so it is a candidate; focus reaches it and the camera follows (REQ-013 criteria 1 and 2). No placement classes were built (DEC-192).


## Amended 2026-12-28 (ISS-087; user agreed)

The strict pass gains a preference: among the strict candidates, those that lie beside the
origin win, that is, whose extent across the direction overlaps the origin's. Only when no
strict candidate does are the other strict ones considered, then the diagonal ones. The
nearest centre still decides within the chosen set.

This replaces the user's ruling of 2026-12-11, that the plain nearest centre was intended
until it was felt in use. The grid prototype (IMP-256) showed it: from a wide cell in the
last row, left went to the row above instead of to the cell next to it.


## Amended 2027-01-02 (SL-058 reconcile, REV-074)

What happens past the output's edge is DEC-520's.
