# Implementation Plan SL-049: Stop cleanly, restart cleanly: the session ends whatever river does, and a restart leaves nothing broken

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Six phases follow the design's sections. Three carry the stop path from the WM
thread outwards: the stop's own sequences (sec-3), the stop as a caller sees it
(sec-2), and the process under `main` (sec-4). Two are independent edges: the
stale socket at launch (sec-5) and readiness with noctalia (sec-6). A last
phase runs both gates and lists the deltas reconcile owes.

```text
needs:   PHASE-01 sequences ──▶ PHASE-02 stop's answers ──▶ PHASE-03 process exit
         PHASE-04 stale socket          (needs nothing above)
         PHASE-05 readiness + watcher   (needs nothing above)
         PHASE-06 close-out             (needs all)

order:   01 → 02 → 03 → 04 → 05 → 06
```

## Sequencing & Rationale

- **PHASE-01 first.** It is inside the WM thread and needs nothing else. It
  makes the ordinary stop reliable before anything escalates around it.
- **PHASE-02 before PHASE-03.** `stop` answers `:exiting` only through
  `*stranded-stop-hook*`; PHASE-03 sets the hook. PHASE-02 alone is the REPL's
  behaviour (hook NIL: `still-running`), so it ends green and useful.
- **PHASE-04 and PHASE-05** need none of the above. They run after PHASE-03 only
  because PHASE-05 edits `main` and `start` again, and serial phases keep the
  edits apart. Either could run in parallel with PHASE-01 to PHASE-03 if wanted.
- **PHASE-06** exists so the governing deltas (DEC-062, DEC-121, SPEC-001
  § Shutdown, IMP-082, DEC-423 (4)) reach audit as a list, not as memory. The
  deltas themselves are written at /reconcile.

## How the plan settles the design's open details

- **U1's home.** A new `src/model/stop.lisp`: the decision is about the stop,
  not the mailbox or the gate. It may hold later stop decisions.
- **R1: withholding sequences.** In the session's own process, the fixture
  config home `stranded-stop` suppresses callers' `manage_dirty` after it has
  made its change. SIGSTOPping river would also withhold sequences, but it
  would also freeze the session's view of the change it needs saved. The seam
  lives only in the fixture; production gains nothing for it.
- **R1: the pending write.** The fixture holds the saver's writes: while a
  hold is set, `write-restart-state` fails, and the saver keeps its snapshot
  unwritten and retries. The fixture clears the hold inside a wrapped
  `stop-saver`. So only `main`'s cleanup calling `stop-saver` can write the
  rename, and a final file that holds it shows the saver was alive and wrote
  during the cleanup, the failure DEC-430's probes found. Before stopping, the fixture waits for a held attempt that
  carries the rename, so the rename has reached the saver. No timing window is
  involved (RV-286 F-2).
- **R4: the after-signal observable.** The fixture config home
  `stalls-cleanup` holds `finish-subscribers` until a cue and reports when it
  is there. Once it has that report, the test checks
  that `/proc/PID/status` shows SIGTERM ignored (SigIgn) before it sends the
  second signal, then releases the stall. The `stopping` line on the test's stream and
  the exit can only come from the cleanup running on after the signal
  (RV-286 F-3).
- **R7's form.** A fresh-process test on the same fixture: a completed stop
  starts the natural cleanup, and an exit request lands while it is stalled.
  The fixture queues a second interrupt behind the request to show the first
  has run before the stall is released, so the test waits for an event, not a
  time (STD-004). The test also sends a SIGTERM during the stall, which covers the ignore at the
  cleanup's start; it cannot stand in for the exit request, which the ignore
  would hide.

The fixture config homes reach orrery internals (`orrery.session::`) in the
session's process. That is test support only, and each says what it reaches
in its header.

## Notes

- Each phase updates the docs its behaviour changes; PHASE-06 adds none.
- The `~/.config/river/init` watcher (PHASE-05) works with the build before this
  slice too: today's `main` prints the ready line on every start. It takes
  effect at the next river session. PHASE-05 checks it on a scratch log; the
  live check comes after promotion and stays open on ISS-059 (RV-286 F-8).
- Each phase runs its own integration witnesses, since `just gate` runs the
  unit suite only (RV-286 F-1).
- ISS-072 (`quit` while sequences are withheld) stays out of scope.
