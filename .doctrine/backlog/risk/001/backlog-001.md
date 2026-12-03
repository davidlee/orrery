# RSK-001: A zero-area window can hold keyboard focus unseen

Found in adversarial review of the SL-003 design (Codex, 2026-12-04).

SL-003's evaluator hides a window whose rounded rect has zero width or
height, because river treats a proposed zero dimension as "the client
decides" (protocol XML, `propose_dimensions`). `send-focus`
(`src/wm/seat.lisp`) gives keyboard focus to the head of the seat's
history without reading the plan, so such a window can hold focus and
receive typing while hidden.

Reach: not from SL-003's commands (edge moves floor at 1/20 of the
container). Only from `tree-set-weight` with an extreme ratio, or a
`share` with more children than pixels.

Accepted for SL-003 by the user (2026-12-04): deferred unless testing
shows something untoward.

Fixes, smallest first:

1. `send-focus` clears river's keyboard focus when the selected window's
   placement has zero area. History and cycling are unchanged. (Codex.)
2. Exclude zero-area windows at the three focus sites: next/previous,
   focus on adopt, fallback on close. The test must be "zero area", not
   "hidden": hidden `overlay` children must stay focusable.

Natural moment: when focus first reads the plan (directional focus,
DEC-018).
