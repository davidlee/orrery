# ISS-021: An unwind in a stop sequence strands river's stop

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## The defect

A stop takes three manage sequences. `end-session` sets `:requested`. The
`:requested` sequence runs `leave-for-stop`, which sets `:leaving` and sends
`manage_dirty` last. The `:leaving` sequence sends river's stop and sets
`:stopped` (`src/wm/wm.lisp:222-259`).

If either stop sequence unwinds before its wakeup or its stop is sent, the
stop is stranded. That can happen through a mailbox item, through
`leave-for-stop`'s contained steps (which catch `error` only), or through
`clear-ended-drags`. Nothing asks for another sequence, so the stop waits for
whatever river sends next. With nothing coming, `orrery:stop`'s join times
out (see ISS-020).

This predates SL-017. RV-074 F-18 found that SL-017's mailbox drain had
promised to recover it. In RV-074, the user chose to withdraw that promise
rather than extend the drain's wakeup rule.

## Constraints a fix must meet

Found while reviewing SL-017:

- **`:requested`.** `leave-for-stop` would need to send its wakeup, or set
  `:leaving`, before its contained steps. The eat cancel and the mode exits
  must still happen before the stop.
- **`:leaving`.** Requesting on every unwind spins when a fault recurs before
  the stop. A bound is needed, such as at most one request per phase.
- **Tests.** Cover a recurring fault, and an unwind from the only queued item.

Related: ISS-020, RSK-008, RSK-009; SL-017 § The publish point.

## Resolved by SL-049 (2026-12-23)

Fixed by SL-049; audited in RV-287, reconciled in REV-055.
