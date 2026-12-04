Decided in SL-004 design (inq-directional-focus; user assent 2026-12-04). Elaborates DEC-018's directional focus.

- Home: a new layer 1 file, direction.lisp, with a pure function (plan window direction) -> window or nil, using DEC-018's algorithm. The same geometric test serves the direction handlers' test oracle (DEC-022) and picks the partner for the group-<direction> commands (DEC-026).
- Candidates: plan entries that are visible. This one test excludes hidden overlay tabs and zero-area windows, because the evaluator marks a zero-area leaf hidden (REQ-014 criterion 2: 'the nearest visible window').
- No wrapping: at the edge of the screen nothing happens.
- The current window's rect is read from the plan even when it is hidden; without a plan entry nothing happens.

Hidden tabs are reached with tree-order focus-next and focus-previous (keys: inq-bindings).

RSK-001 (a zero-area window can hold keyboard focus unseen) is deferred again, option A: no code; RSK-001 updated with the reach under nesting (three nested containers on one axis, each at the 1/20 floor, on a 3840 px output). Rejected for now: send-focus clears river's keyboard focus for a zero-area window (B), a focus-behaviour change outside this slice's subject.