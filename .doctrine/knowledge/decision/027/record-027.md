Decided in SL-004 design (inq-directional-focus; user assent 2026-12-04). Elaborates DEC-018's directional focus.

- Home: a new layer 1 file, direction.lisp, with a pure function (plan window direction) -> window or nil, using DEC-018's algorithm. The same geometric test serves the direction handlers' test oracle (DEC-022) and picks the partner for the group-<direction> commands (DEC-026).
- Candidates: plan entries that are visible. This one test excludes hidden overlay tabs and zero-area windows, because the evaluator marks a zero-area leaf hidden (REQ-014 criterion 2: 'the nearest visible window').
- No wrapping: at the edge of the screen nothing happens.
- The current window's rect is read from the plan even when it is hidden; without a plan entry nothing happens.

Hidden tabs are reached with tree-order focus-next and focus-previous (keys: inq-bindings).

RSK-001 (a zero-area window can hold keyboard focus unseen) is deferred again, option A: no code; RSK-001 updated with the reach under nesting (three nested containers on one axis, each at the 1/20 floor, on a 3840 px output). Rejected for now: send-focus clears river's keyboard focus for a zero-area window (B), a focus-behaviour change outside this slice's subject.


## SL-007 reconcile note

Note 2026-12-05, SL-007 reconcile (RV-035 F-14): DEC-068 moved directional
focus to `src/model/neighbour.lisp`, loaded after `plan.lisp`.
`plan-neighbour` and its helpers (`side-span` to `nearest-window`) moved
unchanged, and their tests moved to `t/neighbour.lisp`.
`direction.lisp` now holds only the tree moves. The behaviour decided here
(visible entries only, no wrap, a hidden starting window) is unchanged.


Note 2026-12-07 (SL-013 reconcile, RV-065 F-8; user reply "agreed"): amended by DEC-137: "visible" means visible in the rule plan (rules only, zoom marks not applied). Directional focus from a window showing a zoom moves to its rule-plan neighbour; render and chrome use the shown plan.


## SL-027 reconcile note

Note 2026-12-11 (DEC-250): a folded **container**'s strip is now one of the
visible plan entries this decision's candidate set is drawn from. It stands for
the window a press on that strip focuses — the container's active window through
the plan's own actives — so "visible plan entries only" is unchanged in meaning,
widened in inventory by one kind of entry: a bar, not a window, that names a
window. Admitted behind `:into-folds`, per caller: `focus` takes it, `group`
does not.
