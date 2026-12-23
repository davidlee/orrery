# Stop cleanly, restart cleanly: the session ends whatever river does, and a restart leaves nothing broken

## User Impact

`orrery:stop`, a SIGTERM and river's own end all finish the session, even when
river stops sending manage sequences or a step fails during the stop. When a
stop cannot finish, orrery says so and stays reachable; it never leaves a WM
thread that nothing can reach. After a crash or a restart, the next orrery has
its control socket, and noctalia's bar and wallpaper are back without a manual
restart of noctalia.

## Context

RFC-009 (v1 programme) groups the v1 backlog by theme. Theme A is PRD-001's
fourth v1 gate: no session-ending failure in two weeks of use. This slice is
its first part, A1 (start, stop and restart). The user chose this scope on
2026-12-23: the five items about stopping and restarting. IMP-179 (promotion
check) and ISS-013 (spawned clients' environment) stay in theme A as separate
work.

The five items, with what the code shows on 2026-12-23:

| item | defect | state of the code |
|---|---|---|
| ISS-020 | `stop` clears `*wm*` after a join that timed out, so a still-running WM thread holds river's one WM binding and nothing can reach it. Seen live 2026-12-07; only SIGKILL ended it. | unchanged: `src/session/session.lisp:283-284` |
| ISS-021 | an unwind in a stop sequence strands river's stop: nothing asks for another sequence. | partly mitigated: the drain now asks for one more sequence when a message unwinds it (`:on-stranded`, `src/wm/wm.lisp:425`). An unwind in `clear-ended-drags` (before the drain) or inside `leave-for-stop`'s contained steps is not covered. |
| ISS-043 | a second SIGTERM during `main`'s cleanup exits SBCL mid-cleanup: the saver's last write and the socket file's removal can be skipped. Reproduced: 24 of 30 runs with two signals 0-6 ms apart. | unchanged: `src/session/main.lisp:84-115` |
| IMP-082 | a crash leaves the control socket file behind; orrery never removes a file it finds (DEC-121), so the next session runs without a socket. The user agreed on 2026-12-06 that the launcher should remove a stale file. | unchanged |
| ISS-059 | across an orrery restart, noctalia lost its bar and wallpaper and did not recreate them (2026-12-21). About 25 earlier restarts did not. Cause not reproduced. | unchanged; `~/.config/river/init` starts noctalia once, after the first "orrery: managing" line |

Related memory: river closes layer surfaces mapped while no WM has bound
`river_layer_shell_v1`, and noctalia does not recreate them
(`mem.fact.orrery.layer-shell-startup-race`). River keeps mapped surfaces when
the WM disconnects (checked in research, 2026-12-23); ISS-059 was a surface
created in the gap between two orreries (DEC-427).

Governing: ADR-002 (the WM thread owns all state; other threads reach it by
mailbox), ADR-003 (pure decisions below, thin appliers above). Standards:
STD-004 (wait for an event, not a guessed time) and STD-005 (a river test only
for what a unit test cannot show) shape the tests.

## Scope & Objectives

1. **A stop never orphans the WM (ISS-020).** `stop` clears `*wm*` only once the
   WM thread has ended. A timed-out stop reports that the WM is still running,
   to the caller and in the session log. A stop also finishes when river sends
   no more manage sequences: under `main`, a waiting stop that times out makes
   the process exit with its cleanup done (DEC-430). Only a waiting caller
   escalates; a stop started on the WM thread, and `quit`, rely on river
   (DEC-431; ISS-072 stays in the backlog).
2. **A stop sequence that unwinds is not stranded (ISS-021).** Every unwind in
   the `:requested` and `:leaving` sequences leads to another sequence, with a
   bound so a recurring fault does not spin: a `:leaving` sequence sends stop
   first, and one re-request per stop covers the rest (DEC-424, DEC-431). A
   stop still stranded is ended by a waiting caller's deadline (DEC-430). The
   eat cancel and the mode exits still come before river's stop.
3. **Cleanup survives a second signal (ISS-043).** Once `main`'s cleanup has
   begun, a SIGTERM does not cut it short. The saver's last write and the
   socket file's removal both happen. Every wait in the cleanup is bounded,
   except a saver write that hangs in the kernel (DEC-425's residual).
4. **A stale socket is removed at launch (IMP-082).** The launcher removes the
   socket file only when it is stale, telling it from a live one by a refused
   connect, as the item proposes. orrery's own rule (DEC-121: never remove a
   file it finds) stands.
5. **noctalia survives an orrery restart (ISS-059).** The cause is evidenced
   from the session log and journal in place of a reproduction (DEC-427).
   orrery's "managing" line means river has processed its binds, and the
   river init restarts noctalia after each such line (DEC-432).

## Non-Goals

- IMP-179, a promotion check that loads the user's config against a candidate
  build. Separate work in theme A.
- ISS-013, the environment spawned clients inherit. Separate work in theme A.
- RSK-008, RSK-009 and RSK-013, moved to post-v1 on 2026-12-23. A fix here
  that also closes one of them is welcome, but none is a goal.
- Why river withheld manage sequences on 2026-12-07 (ISS-020's trigger). This
  slice makes orrery's stop survive it; the cause is river's.
- Changing noctalia upstream to recreate surfaces when an output returns.

## Affected surface

- `src/session/session.lisp`: `stop`, the teardown that clears `*wm*`.
- `src/session/main.lisp`: `main`'s cleanup and its signal handling.
- `src/wm/wm.lisp`: `end-session`, `leave-for-stop`, the manage sequence's
  stop phases and `clear-ended-drags`.
- `src/session/control.lisp`: the socket path and start report, if the stale
  check shares code with orrery.
- `scripts/session`, `scripts/session.lisp`: the launcher's stale-socket check.
- `~/.config/river/init`: the restart loop and noctalia's start, if ISS-059's
  fix lives there. That file is outside this repository; changing it needs the
  user's agreement.
- `t/`: unit tests for the stop-phase decisions; river tests (STD-005) for a
  stop with no manage sequences, an unwind in each stop phase, two SIGTERMs,
  and a stale socket.

## Risks, assumptions, open questions

Settled in design (2026-12-23): OQ-1 by DEC-430 (a process exit under `main`,
not a WM-thread wakeup), OQ-2 by DEC-424 and DEC-431 (one re-request per stop),
OQ-3 by DEC-425, OQ-4 by DEC-426, OQ-5 by DEC-427 and DEC-432. The questions
below are kept as asked.

- **OQ-1, the last-resort stop (ISS-020).** How the WM thread notices a stop
  when river sends no manage sequence. ISS-020 offers two options: check a stop
  flag on every dispatch, or close the display fd. The answer touches ADR-002's
  rule that only the WM thread changes state.
- **OQ-2, the bound (ISS-021).** At most one re-request per phase, as the item
  suggests, or a count kept per stop.
- **OQ-3, the signal window (ISS-043).** Ignoring SIGTERM during cleanup means a
  hung cleanup needs SIGKILL. That is acceptable only if every wait in it has a
  bound. The design must show that each one does.
- **OQ-4, stale or live (IMP-082).** A refused connect proves only that nothing
  listens now. The launcher runs once, at session start, so the item judges
  the remaining risk acceptable. The design must confirm that.
- **OQ-5, ISS-059's cause.** Not reproduced. If it is a monitor sleeping (DP-3)
  rather than the restart, the fix may be in the river init's noctalia handling
  and not in orrery at all.
- **Assumption:** headless river can show a stop with no manage sequences, and
  two signals in quick succession. The existing kill test
  (`a-kill-recovers-recent-state`, `t/session-script.lisp`) suggests it can.

## Verification

- Unit tests for every pure stop decision: which phase re-requests, and the
  bound.
- River tests for what only river shows: a stop while river sends no
  sequences, an unwind in each stop phase, two SIGTERMs, a stale socket at
  launch. Each waits on an event, not on a sleep (STD-004).
- ISS-059: the cause evidenced on the item from the session log and journal, in
  place of a reproduction (DEC-427, user agreed 2026-12-23), then a live check
  by the user after the fix.
- The gate, lint at zero warnings (POL-001), and the default-perturbation run
  (POL-002), all green.

## Summary

Done when every way of stopping finishes or says why it could not, with
`*wm*` cleared only after the WM thread has ended; an unwinding stop sequence
always leads to another, within a bound; a second SIGTERM cannot cut `main`'s
cleanup short; the launcher removes a stale socket and leaves a live one; and
noctalia's bar and wallpaper survive an orrery restart. Suites, lint and
perturbation green.

## Follow-Ups

- IMP-179 and ISS-013: the rest of RFC-009 theme A1.
- Slice A2 (lock and protocol limits).
