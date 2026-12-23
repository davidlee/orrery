# Review RV-287 — reconciliation of SL-049

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Conformance audit of SL-049, run from the jj workspace `.worktrees/sl-049`
(not the default workspace, whose `@` sits on other sessions' chain). Surface
reviewed: the source commits d0b9f53f (PHASE-01), 37a28fe3 (02), 93f3b64a (03),
3e7abff1 (04), 503eddbb (05), diffed against d0b9f53f~1; PHASE-06 touched no
source. `~/.config/river/init` (outside the repo) diffed against
`init.pre-sl-049`.

Lines of attack:
- sec-2: one deadline; `*wm*` cleared only by tear-down; answers NIL /
  `:stopped` / `:exiting` / `still-running`; the stranded-stop hook.
- sec-3: phase order (DEC-424), send-then-mark in `leave-for-stop` (DEC-431),
  one re-request per stop, pure decision in L1 (ADR-003).
- sec-4: one shutdown claim shared by SIGTERM and the natural path; exit runs
  on main's thread; SIGTERM ignored from the cleanup's first step (DEC-425);
  every cleanup wait bounded; windows in which a signal still skips cleanup.
- sec-5: stale-socket check order (path rules, lstat socket + owner, connect,
  identity, unlink) and its effect on DEC-121 point 5.
- sec-6: ready line only after river answered the sync; watcher behaviour.
- sec-7: each witness U1, U2, R1-R7 exists and tests behaviour (STD-002,
  STD-004, STD-005); fixtures under t/fixtures/ (STD-003).
- Governance deltas (notes § Governing deltas for reconcile), commitment
  ledger variances C-37 and C-62, and the autonomy-log lines flagged for audit.
- `doctrine slice conformance 049` cells.
- Gates (POL-001, POL-002) re-run on the workspace tip 1bcf0f65.

## Synthesis

**Closure story.** SL-049 delivers what its design locked. Every stop path
now ends or says why not:

- `stop` uses one deadline. It answers NIL, `:stopped` or `:exiting`, or it
  signals `still-running`. Only `tear-down` clears `*wm*` (ISS-020, RSK-009).
- A stop sequence cannot strand the stop. A `:leaving` sequence sends stop
  first. `leave-for-stop` sends, then marks. One re-request per stop, decided
  by the pure `re-request-stop-p` in L1 (ISS-021).
- Under `main`, a stranded stop and SIGTERM end the process the same way: one
  shutdown claim, the exit on main's thread, and SIGTERM ignored from the
  handler and from the cleanup's first step (ISS-043).
- The launcher alone removes a stale socket. orrery's own start still never
  removes a file (IMP-082).
- "orrery: managing" now waits for river to answer a sync. The river init
  restarts noctalia on each ready line (ISS-059; the user's live check is
  still outstanding).

Every witness in sec-7 exists and tests behaviour: U1 (`t/stop.lisp`), U2
(`t/control.lisp`), and R1-R7 (`t/shutdown.lisp`, `t/session-script.lisp`).
The river tests wait for events (STD-004) and use fixture config homes
(STD-001, STD-003). Gates re-run on the workspace tip, before and after F-1's
fix: unit 0 failed, lint 0 warnings (POL-001), integration 215 tests with 0
failed, perturb all pass (POL-002).

**Findings.** 13 findings, no blocker.
- One code fix (F-1): the stale-socket probe connected before it checked the
  owner. Fixed in 818db97b, test first.
- Eight canon deltas (F-3 to F-10): the code is right, and the design,
  decisions, spec and selector registry lag it. All of them go to reconcile.
- One follow-up (F-11, RSK-016).
- Two tolerated (F-2, F-12) and one aligned (F-13).

**Standing risks.**
- RSK-016: the ready line shares an unlocked stream with other threads. A
  garbled line costs noctalia its restart for that start.
- ISS-059 is unproven live until the user restarts orrery in a new river
  session (PHASE-06/EX-3).
- DEC-425's residual: a saver final write that hangs in the kernel needs
  SIGKILL.
- `:again` (a full backlog) and a foreign-owned socket are covered only by the
  pure table, not live (PHASE-04 run).

**Tradeoffs consciously accepted.**
- F-2: SIGTERM at start-up, before main's unwind-protect, still skips the
  cleanup.
- F-12: red evidence that was a crash, a red run with no standing test, and
  red reached by reverting.
- DEC-431: `quit` and a WM-thread stop do not escalate (ISS-072).

**Route for a human reader.**
- Shutdown path: `stop` → `stranded-stop` → `*stranded-stop-hook*` =
  `request-process-exit`. That interrupts main's thread with `exit-process`,
  which takes the claim and exits, and main's `unwind-protect` cleanup then
  runs (`src/session/session.lisp`, `src/session/main.lisp`). R1
  (`a-stranded-stop-exits-through-mains-cleanup`) shows the cleanup's saver
  write landing after a stranded stop. R7 shows a late request does nothing.
- Sources worth opening: `doctrine show DEC-430` (why the exit runs on main's
  thread), `doctrine show DEC-425` (SIGTERM), `doctrine show DEC-424` (phase
  order).

## Reconciliation Brief

### Per-slice (direct edit)
- design.md sec-4 (F-3): replace "takes the same claim after its join returns
  and before its cleanup begins" with: the claim is the cleanup's first step.
  main's body and cleanup run under `without-interrupts`, re-enabled for the
  body and for the cleanup's waits, so the transition (claim, then ignore)
  cannot be interrupted.
- design.md sec-6 (F-5): drop "The pid stays the child's until it is reaped,
  so the watcher never signals another process". State instead: the watcher
  signals its recorded pid only while `/proc/PID/comm` is noctalia's
  (`noctalia` or `.noctalia-wrapp`). A reused pid that is another noctalia is
  accepted residue.
- Selector registry (F-10), the load-bearing change:
  - `doctrine slice selector add 049` (design-target): `orrery.asd`,
    `src/model/stop.lisp`, `t/stop.lisp`, `t/layer-shell.lisp`,
    `t/layers.lisp`, `t/restore.lisp`, `t/seat.lisp`.
  - `doctrine slice selector rm 049`: `src/model/mailbox.lisp`,
    `t/mailbox.lisp`, `t/session.lisp`.
  - Mirror the change in design.md sec-8's table: the `post-to-manage`
    docstring row moves to `src/session/session.lisp`; the stop-decision row
    names `src/model/stop.lisp` and `t/stop.lisp`; the test row names the
    files actually changed.

### Governance/spec (REV)
- SPEC-001 (F-6):
  - § Shutdown: one deadline; the answers NIL, `:stopped`, `:exiting`, or a
    log line and `still-running`; `*wm*` cleared only by tear-down; the
    stranded-stop exit under main; SIGTERM ignored from the handler and from
    the cleanup's start, with one shutdown claim. Remove the RSK-009 and
    ISS-043 sentences.
  - § Startup: the ready line is printed once river answers the first sync,
    and only when the WM is not finished, not stopping, and has the layer
    shell bound.
  - § Control interface: the launcher carve-out to "never removes a file".
- DEC-062 (F-7): add the last-resort clause. A process exit under main skips
  the first phase, so there is no eat cancel and no mode exit, and river may
  eat one key across the restart.
- DEC-121 (F-8): point 5 holds for orrery's own start; the launcher alone
  removes a stale socket (DEC-426 (1), (2)); add residual DEC-426 (4).
- DEC-423 (F-4): add `:exiting` as the answer under main. The worst case
  becomes `:timeout` plus the run time of an `end-session` call that has
  already started.
- DEC-425 (3) (F-3): `enable-interrupt :ignore` stays the way SIGTERM is
  ignored. `without-interrupts` guards only the transition into the cleanup,
  not its waits.
- DEC-432 (2) (F-5): the comm-checked kill, as in sec-6 above.

### Backlog body (with close's resolution)
- IMP-082 (F-9): replace "the launcher runs once at session start" with "the
  init loop is serial" (DEC-426 (5)).

## Reconciliation Outcome

User agreed to the drafts on 2026-12-23 ("yes").

### Direct edits applied
- design.md sec-4: the claim is the cleanup's first step; the step into the
  cleanup cannot be interrupted (F-3).
- design.md sec-6: the watcher's kill is checked against `/proc/PID/comm`;
  reused-pid residue added (F-5).
- Selector registry: added `orrery.asd`, `src/model/stop.lisp`,
  `t/stop.lisp`, `t/layer-shell.lisp`, `t/layers.lisp`, `t/restore.lisp`,
  `t/seat.lisp`; removed `src/model/mailbox.lisp`, `t/mailbox.lisp`,
  `t/session.lisp`. `slice conformance 049`: 24 conformant, 0 undeclared,
  0 undelivered. design.md sec-8 table mirrors it (F-10).
- IMP-082 body: premise corrected to "the init loop is serial" (F-9).

### REVs completed
- REV-055 (`reconcile-sl-049`): done. SPEC-001 § Startup and shutdown,
  § Shutdown and § Control interface landed by hand (F-6).
- Decisions are not REV targets; amended in their bodies with
  `knowledge edit --body-mode append` and recorded in REV-055's narrative:
  DEC-062 (F-7), DEC-121 (F-8), DEC-423 (F-4), DEC-425 (F-3), DEC-432 (F-5).

### Withdrawn / tolerated / elsewhere
- F-1: fixed in code (818db97b) during audit.
- F-2, F-12: tolerated; rationale in their dispositions.
- F-11: follow-up, RSK-016.
- F-13: aligned.

Reconcile pass complete; handoff to /close.
