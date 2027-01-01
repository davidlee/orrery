# ISS-104: a-stop-meets-a-subscriber-at-each-edge can fail on a loaded machine

Found by SL-058's audit (RV-329, reviewer M1): 3 failures in 1,200 runs of the unpatched tree, while other processes loaded the
machine. Not from the slice. STD-004 (tests wait for an event, not for a guessed time) is the first thing to look at.
