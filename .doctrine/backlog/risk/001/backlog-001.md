# RSK-001: A zero-area window can hold keyboard focus unseen

Found in adversarial review of the SL-003 design (Codex, 2026-12-04).

SL-003's evaluator hides a window whose rounded rect has zero width or
height, because river treats a proposed zero dimension as "the client
decides" (protocol XML, `propose_dimensions`). `send-focus`
(`src/wm/seat.lisp`) gives keyboard focus to the head of the seat's
history without reading the plan, so such a window can hold focus and
receive typing while hidden.

Reach (corrected 2026-12-04, RV-007 F-5): SL-003's commands can produce it.
The edge-move floor is 1/20 of the extent the current rule divides, and
weights are kept across rule changes. A window at the stack floor under
`master-stack` can be 1/200 of the width under `share-h`. Replay: `share-h`
with A, B, C; shrink A and C to the floor; promote B; cycle to
`master-stack`; shrink A's bottom edge to the floor; cycle back to
`share-h`. On an 80 px wide output A is 0.4 px and rounds to zero. More
rounds reach it on a wider output. Also from `tree-set-weight` with an
extreme ratio, or a `share` with more children than pixels.

Accepted for SL-003 by the user (2026-12-04): deferred unless testing
shows something untoward. Confirmed by the user on the corrected reach
(2026-12-04): the deferral stands; their one output is a 4k monitor.

Fixes, smallest first:

1. `send-focus` clears river's keyboard focus when the selected window's
   placement has zero area. History and cycling are unchanged. (Codex.)
2. Exclude zero-area windows at the three focus sites: next/previous,
   focus on adopt, fallback on close. The test must be "zero area", not
   "hidden": hidden `overlay` children must stay focusable.

Natural moment: when focus first reads the plan (directional focus,
DEC-018).

Deferred again in SL-004 design (user, 2026-12-04; DEC-027). Directional focus
selects only visible plan entries, so it never selects a zero-area window and
does not worsen this. Nesting widens the reach: the 1/20 resize floor
multiplies across levels. On a 3840 px output one level leaves 192 px, two
leave 9.6 px, three leave 0.5 px, which rounds to zero: three nested
containers on one axis, each shrunk to the floor. The paths that can still
focus such a window are unchanged: next/previous, focus on adopt, fallback
after a close.
