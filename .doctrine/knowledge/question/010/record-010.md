# QUE-010: Does a subscriber's nonlocal exit during an unwinding step need a guard, or is the lost report a documented limit?

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Found by SL-017 PHASE-04/VA-1 (probe `.doctrine/state/slice/017/va1-probe.lisp`, gitignored; notes § Implementation run, PHASE-04 entry).

Evidence: `publish-state` runs state subscribers in manage's cleanup. A `throw` from a subscriber skips the later subscribers and the publish; the published-state slot already holds the new snapshot, so a skipped subscriber's next `old` is one it never received. WM state stays consistent and `manage_finish` is still sent (river.lisp's own `unwind-protect`). A throw to a missing tag becomes a `control-error`, contained and reported. If a subscriber throws while a step's error is unwinding the sequence, the throw replaces that error, and `skip-event` never reports it.

Inference: the loss is one report and one publish, not inconsistent state, so the run judged it within PHASE-04/VA-1's bound and did not halt.

Options: (a) accept as a documented limit (README / design note: subscribers must not exit nonlocally); (b) a subscriber contract plus a guard (e.g. a `catch`-all or `unwind-protect` per subscriber) — a design change touching the cleanup that runs after stack exhaustion; (c) leave to ISS-021's follow-up if the same machinery changes there.
