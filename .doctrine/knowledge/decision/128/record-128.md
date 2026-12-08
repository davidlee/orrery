# DEC-128: The pointer hits a visible tile of the stored plan as rendered; one rule serves grab, marker and drop

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Note, 2026-12-07 (SL-016 reconcile, RV-075)

Widened by SL-016: the pointer hits floats first, topmost first, then a tile by the existing rule (tie-break unchanged).

## Note, 2026-12-08 (RV-094 F-1, IMP-109)

The hit test stands as written. What the drag keeps afterwards is a fresh plan:
the press takes the focus (a claimed press is still a press on that window), and
the focus history is an input `plan-current-p` compares, so a drag carrying the
rendered plan is dead at its first step. `drag-plan` is `(fresh-plan wm cell)`,
read after the press focuses (SL-012's design § The pointer target).
