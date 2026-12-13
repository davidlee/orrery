SL-029 PHASE-04 (RV-137 F-1) reached a wrong design ruling from a test that
built a selection by hand after `take-focus` (t/tiers.lisp). `(setf seat-focus)`
stores a fresh `mru-raise` list, and `selection-applies-p` needs the history to
be `eq` and the focus to be the selection's window (DEC-083). So moving focus
to a pin voids the run. The hand-built state could never occur, and the finding
it supported was not reproducible through commands. The ruling was reversed
(notes.md § Autonomy log, CKPT-3).

How to apply: in seat, focus and selection tests, reach the state through the
commands that produce it. When a finding rests on a hand-built state, first
reproduce it through commands. A negative control must also void what the
real path voids.
