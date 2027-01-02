# ISS-104: a-stop-meets-a-subscriber-at-each-edge can fail on a loaded machine

Found by SL-058's audit (RV-329, reviewer M1): 3 failures in 1,200 runs of the unpatched tree, while other processes loaded the
machine. Not from the slice. STD-004 (tests wait for an event, not for a guessed time) is the first thing to look at.

## Resolution (2027-01-02)

The test was wrong, not orrery. A WM that has published no state has no snapshot to give a new subscriber, so the snapshot comes
with the first publish, and a stop before that gives `stopping` alone (`an-interrupted-restore-gives-only-stopping` tests it). In
the test's first case the subscribe's own call ran in the WM's first sequence, and the stop could close the queue before that
sequence ended with its publish.

Evidence: with 0.3 s of sleep put before each WM's first publish, the test failed with the message seen under load, and so
did `a-stop-broken-off-is-finished-by-the-next`. With `publish-first-state` (`t/fixtures/subscribers.lisp`) in both, the whole
subscriber suite passes under the same delay. The same delay over the whole unit suite was started and not finished.

Unchanged: a client that subscribes before the first publish can get `stopping` with no snapshot. `docs/control-socket.md` now says so.
