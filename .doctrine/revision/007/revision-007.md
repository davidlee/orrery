# REV-007: Spell out directional focus priority in REQ-014

## Rationale

REQ-014 says to choose the nearest visible window in the requested
direction. DEC-018 and DEC-027 define how the candidate pool is chosen.
The implementation and its test prefer a window that starts at or beyond
the focused window's edge, even when a candidate that overlaps that edge
has a closer centre.

During the SPEC-002 review, the user confirmed the behaviour with
"I think the code is correct" and approved the revision with
"let's go ahead with the REV on the basis you outlined above".

## REQ-014 acceptance criterion 2

Before:

> Focus moves by direction (left, right, up, down) to the nearest visible window in that direction, in any layout.

After:

> Directional focus (left, right, up, down) considers other visible windows whose centres lie farther in the requested direction, in any layout. If any candidate's near edge is at or beyond the focused window's far edge in that direction, use only those candidates. Focus the candidate with the nearest centre. If there is no candidate, keep focus where it is.

`plan-neighbour-prefers-a-farther-strict-candidate-to-a-nearer-diagonal`
and `plan-neighbour-falls-back-to-the-nearest-beyond-without-a-strict-candidate`
in `t/direction.lisp` exercise the priority and its fallback.
