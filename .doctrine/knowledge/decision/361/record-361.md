Model (pure): two pending gestures share one reader. `pending-switch` (snapshot and position) stays. A new `pending-step` holds the directional candidate occurrence and its pool rect, the origin of the next step (DEC-360). `gesture-candidate` answers the candidate occurrence of either. `:selecting` is unchanged: it has no candidate.

WM (thin): the switch-only sites generalise rather than copy. `seat-switch` becomes `seat-pending` (any pending gesture); `pending-candidate`, `active-cell`, `capture-departures` and `settle-departures` read `gesture-candidate`; `commit-switch` becomes `commit-pending`, which restores a suppressed candidate through the `restore-last` path (DEC-345) and then raises it as the switcher does; `drop-from-switch` becomes `drop-from-pending`.

Preview (DEC-357): a pure `unsuppressing` answers a tree and floating list with the candidate's minimised marks cleared, the set `restore-item` clears. `plan-inputs` evaluates from it while a gesture is pending; nothing is stored. The focus-history filter keeps the candidate.

REQ-065 and REQ-067 then hold for every pending gesture in one place. The switcher's tests stay unchanged.