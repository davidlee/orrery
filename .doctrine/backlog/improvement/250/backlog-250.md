# IMP-250: The feed numbers its publications, and a subscriber may ask to continue after one

From RFC-012 question 10 (the feed's contract). A subscriber that reconnects
gets a snapshot and cannot learn what it missed; SL-033 (the event stream) put
replay out of scope. Nor can it join a stored history to the live feed: `ts`
is no cursor, since two subscribers can get slightly different times for the
same change (`docs/control-socket.md`).

## Sketch, 2026-12-26 (proposed, not agreed)

- Each publication gets the next number, `seq`, given on the WM thread in
  `publish-state` (`src/wm/restore.lisp`). The events of one publication share
  it, as they share `actor`.
- `seq` counts within one run of orrery. The pair (`started`, `seq`) is the
  cursor. The snapshot carries the `seq` it reflects.
- `subscribe` takes an optional cursor. The answer is either what followed it
  or a snapshot marked as a reset. Orrery may always answer with a reset, so
  the contract can precede any replay.
- Orrery stores nothing on disk. A durable history belongs to a recorder in
  another process that speaks the same contract.

## Open

- Whether orrery keeps the last few publications in memory, to bridge a short
  disconnection. Not until a gap proves to matter.
- A subscriber that names `events` sees holes in `seq`. A hole then means
  "nothing you asked for", never "you missed something"; the docs must say so.
