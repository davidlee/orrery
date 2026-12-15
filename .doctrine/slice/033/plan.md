# Implementation Plan SL-033: Event stream: external programs subscribe to WM events over the control socket

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

The plan goes up the layers (ADR-003): the facts in the snapshot, the queue, the
pure events and their lines, then the threads, then a real river. Each phase
ends green and leaves a running orrery that behaves as before, until PHASE-07
makes `subscribe` work.

```text
PHASE-01 title, app id; saver skips      PHASE-03 waitable, change queue
   |            \                            |
PHASE-02 keyboard, run                       |
   |            /                            |
PHASE-04 snapshots to events                 |
   |                                         |
PHASE-05 lines, times, the request           |
   |                                         |
PHASE-06 the subscriber thread <-------------+
   |
PHASE-07 subscribing, an orderly stop
   |
PHASE-08 failures, races, a stalled reader
   |
PHASE-09 headless river, docs, perturbation, the live check
```

PHASE-03 depends on nothing before it. It stays third because the saver it
touches gains a test for what it skips in PHASE-01, which then also guards the
split.

## Sequencing & Rationale

- **The fixtures come first in PHASE-01.** The helpers in
  `t/fixtures/restart-state.lisp` rebuild values slot by slot. A helper that
  drops a new fact makes both snapshots equal in it, and a test of that fact then
  proves nothing.
- **The saver's skip lands with the title, not later.** From the moment the
  snapshot holds titles, every title change publishes. Without the skip each one
  would write the state file.
- **The split of `waitable` is its own commit in PHASE-03.** The saver runs on
  the handoff in the live session. Its tests pass unedited before the queue is
  built on the result.
- **Events before lines (PHASE-04, PHASE-05).** What is an event, and in what
  order, is the larger decision and is tested on plists. The wire adds names,
  types and the time.
- **The thread without a server (PHASE-06).** Every way a subscriber ends can be
  driven by closing its queue or its peer's socket. That needs no WM and no
  accepting thread, so the endings are settled before the hand-over depends on
  them.
- **PHASE-07 and PHASE-08 split the server work.** PHASE-07 writes the hand-over
  and the stop whole, the refusal under the lock included, and tests what
  happens when all goes well. PHASE-08 forces the interleavings. The design
  review could not settle these by reading, so they get their own phase and
  negative controls.
- **The live check is last** and is the user's: it needs the new orrery running
  in their session.

## Notes

- **A WM without river.** Today every server test that needs a WM runs under a
  headless river (`with-session`). The design asks for server tests without one,
  and the interleavings need a WM thread the test can hold. PHASE-07 builds that
  fixture, from the stub `t/restore.lisp` already has. If it cannot be made small, `/consult`: the fallback is
  `with-session`, in the integration suite, at a cost in time.
- **Which file holds the `subscriber` struct.** The server's file and the
  subscriber's each use the other. `subscribers.lisp` comes second and owns the
  struct, and `control.lisp` calls its functions. The other way round, an accessor
  compiled before its struct fails the lint.
- **The race that hides itself.** A subscriber thread wrongly started after a stop
  cleans up at its first write. Its test therefore runs under a WM whose
  restore hold is on, which runs calls and publishes nothing, and releases the hold
  only for its last check (PHASE-08).
- **Suite time.** Both suites are at or over their budgets (CHR-027, CHR-028).
  The budgets report and do not fail. The server reads its deadlines when it
  starts, so the new tests can use tens of milliseconds.
- **Where the stream is documented.** The design says README. The socket's
  protocol moved to `docs/control-socket.md`, so the description goes there and
  README links to it.
- **Between PHASE-05 and PHASE-07** a `subscribe` sent to the socket is answered
  `internal`; before the slice it was `unknown-command`. Nothing sends one.
- **No routed findings.** RV-176 and RV-177 routed none to a probe, a control or
  a demonstration, so no criterion is copied from them.
- **Plan review.** RV-178 (commitments) and RV-179 (sequencing) raised fourteen
  findings. All were accepted and the plan was revised for them.
