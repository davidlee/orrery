# DEC-385: seat-switch and drop-from-switch stay switch-only beside seat-pending; amends DEC-361

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

The gesture slot has two readers. `seat-pending` answers any pending gesture, a
switch or a reach step, and every site that reads the candidate a gesture
previews goes through it (with `pending-candidate`). `seat-switch` answers the
pending switch or NIL, for the operations that apply only to a switch:
`step-switch` and `drop-from-switch`. One filters the other; there is no
parallel path, which was DEC-361's aim.

`drop-from-switch` stays switch-only because a reach step needs no drop: a
closed window or dissolved container leaves the step unresolved, and a
container step re-derives its window (SL-041 design sec-4, RV-248 F-1).

Amends DEC-361, whose WM paragraph listed both renames. Ruled by the user in the
SL-041 design review, 2026-12-18.
