# RSK-012: Quick click on a drag binding can leave a stuck pointer grab (no op_release)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by the Opus review of SL-012 PHASE-06 (C4, 2026-12-06), from river's
source (Nix store copy of river-0.6.0-dev; line numbers are that copy's).
Evidence, not yet observed live.

- A bound pointer press puts river's cursor in `.ignore` mode (Cursor.zig
  ~L478-485). A release in `.ignore` mode with no button held returns to
  `.passthrough` and schedules no `op_release` (~L547-555); `op_release` is
  scheduled only for a release in `.op` mode (~L558-560).
- `Seat.manageFinish` starts the op whether or not a button is still held
  (~L1162-1168).
- So if the button is released before the `manage_finish` of the press's
  sequence (river batched the release before `manage_start`, or orrery was
  slow: GC, busy mailbox), `op_release` never comes. River keeps the grab;
  orrery's drag stays running and guard 3 blocks every drag until liveness
  breaks (a tree edit, a context switch, a lock).
- The design premise "every grab has a release" (§ The drag session → Start,
  guard 1) does not hold in this window.

Candidate fix (needs a decision): end the drag also on the starting pointer
binding's `released` event (post `drag-finish`; it is idempotent). That
contradicts DEC-010 ("a drag ends on op_release, never on a binding's
released"), so it needs the user's ruling and a DEC-010 amendment. PHASE-09's
headless gesture test could add a press-and-release-in-one-flush case to
measure it.
