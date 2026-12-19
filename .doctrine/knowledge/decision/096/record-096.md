# DEC-096: A membership is a leaf in a cell’s tree; attach, detach and move are the operations; orphans are derived and attach-orphans is the way back

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Note, 2026-12-07 (SL-016 reconcile, RV-075)

Widened by SL-016: a membership is a tree leaf or a floating entry (ADR-005 amended by REV-021).



## Note (2026-12-08, SL-018 reconcile, RV-086 F-4; user reply "agreed")

A container move (`move-container-to-context`) applies this window by window but is not attach-then-detach: both trees are stored together, so no window is in no context at any step. Each arriving window's occurrence goes to the back of the commanding seat's history only (DEC-216).

## Note (2026-12-19, SL-042 reconcile, RV-265; user reply "y")

Amended by DEC-380 for one case: the `attach-window` command on a window the current context already holds focuses it through `focus-window`, which opens it when minimised. The L2 attach (`attach-to-context`, `place-in-context`) still leaves a held window alone; a held window in another context is still a no-op.
