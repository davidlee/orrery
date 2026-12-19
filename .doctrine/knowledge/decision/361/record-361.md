Model (pure): two pending gestures share one reader. `pending-switch` (snapshot and position) stays. A new `pending-step` holds the stop's subject (a window, or a container by id) and its cell; the candidate window and the next step's origin rect (DEC-360) are derived from the current pool on each read (amended by DEC-363 and DEC-364). `gesture-candidate` answers the candidate occurrence of either. `:selecting` is unchanged: it has no candidate.

WM (thin): the switch-only sites generalise rather than copy. `seat-switch` becomes `seat-pending` (any pending gesture); `pending-candidate`, `active-cell`, `capture-departures` and `settle-departures` read `gesture-candidate`; `commit-switch` becomes `commit-pending`, which restores a suppressed candidate through the `restore-last` path (DEC-345) and then raises it as the switcher does; `drop-from-switch` becomes `drop-from-pending`.

Preview (DEC-357): a pure `unsuppressing` answers a tree and floating list with the candidate's minimised marks cleared, the set `restore-item` clears. `plan-inputs` evaluates from it while a gesture is pending; nothing is stored. The focus-history filter keeps the candidate.

REQ-065 and REQ-067 then hold for every pending gesture in one place. The switcher's tests stay unchanged.


Amended 2026-12-19 (SL-041 reconcile, user agreed): as amended by DEC-363 and DEC-364 (`pending-step` holds its subject, a window or a container by id, and its cell; window and rect derived on every read) and DEC-385 (`seat-switch` and `drop-from-switch` keep their names and stay switch-only beside `seat-pending`).
