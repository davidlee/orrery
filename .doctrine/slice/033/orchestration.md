# SL-033 orchestration sketch

A working note for whoever drives this slice to audit. **Not a contract.** The
design and `plan.toml` outrank it. Change it as the run teaches you something.
Durable lessons go to `notes.md`, not here.

Written 2026-12-15 against: design **locked**; plan **accepted by the user**
(RV-178 and RV-179 concluded); slice `ready`, 0/9 phases; phase sheets
materialised with objectives only.

| | |
|---|---|
| plan | `plan.toml` (9 phases, run in id order) · `plan.md` (rationale; read § Notes before any charter) |
| design | `design.md` (locked; the authority for every criterion) |
| binding rows | `commitment-ledger.toml` (214 commitments, 43 proofs, 3 variances) |
| runtime | `phases/phase-NN.{md,toml}` (scratch, regenerable) |
| harvest | `notes.md` (`## Implementation run` and `## Autonomy log` go here) |
| precedent | `../030/orchestration.md` and `../030/notes.md` § Implementation run: same machinery, run end to end on 2026-12-14 |

## What is hard about this slice

PHASE-01 to PHASE-05 are pure or nearly so, and a test matrix catches most
mistakes. PHASE-06 to PHASE-08 are threads, sockets and a lock. There, a test
can pass because it never reached the interleaving it names. So the stronger
review goes to the threads, and negative controls matter more than test counts.

## Shape: super-orchestrator, eight charters, mostly pi

```
seat (Opus, /super-orchestrator)          hand-backs only; escalations; morning report
  └── sub-orchestrator (Opus)             1–2 phases; phase sheets, gates, commits, doctrine
        ├── pi `implement`                red tests, green code, repairs, refactors
        ├── pi `judgement`                per-criterion oracle; first-pass review
        ├── Sonnet capsule-worker         only after a pi task fails twice
        └── Opus capsule-worker           a diagnosis two attempts missed
  Codex gpt-6.2-sol                       two checkpoint reviews, via `codex:ask`,
                                          each over its own pi threads
```

| charter | phases | weight | why grouped |
|---|---|---|---|
| A | PHASE-01 | medium | fixtures, two equalities, the saver's skip; every later test rests on the fixtures |
| B1 | PHASE-02 | heavy | who has the keyboard (62 ledger references, the second most of any phase). Charter B was split here during the run |
| B2 | PHASE-03 | small | the queue; a fresh sub-orchestrator |
| C | PHASE-04 | heavy | the vocabulary and `change-events`; the largest matrix (78 references) |
| D | PHASE-05 | medium | lines, times, the request |
| — | **checkpoint 1** (Codex) | | what is said: snapshot, events, wire, queue |
| E | PHASE-06 | heavy | the subscriber thread and each way it ends |
| F | PHASE-07 | heavy | hand-over, stop, the WM fixture without river |
| — | **checkpoint 2** (Codex) | | how it is delivered; its list of interleavings feeds PHASE-08 |
| G | PHASE-08 | heavy | failures, races, the stalled reader |
| H | PHASE-09 | medium | headless river, docs, full perturb |

Serial throughout: one writer. PHASE-03 could run beside PHASE-01/02, but it
shares `saver` tests and `src/packages.lisp` with them, and saves little.

## Machinery

The seat re-probes at preflight. "Confirmed" means run on 2026-12-15.

- **Host gate** (authoritative), repo root, always through `nix develop -c`:
  - `just gate`: confirmed, 15854/15854, lint 0 warnings, 23 s. Unit suite
    6.2 s, over its 5 s budget (advisory). **This is PHASE-08/EX-6's "before"
    time for CHR-027.**
  - `just integration`: confirmed, 1162/1162, 90 s, over its 75 s budget (advisory).
  - `just perturb NAME` and `just perturb`: host only.
  - `nix develop` prints pages of whitespace warnings. Redirect to a file and
    grep the result lines.
- **Never run a host gate while pi compiles or edits**: the gate would read a
  half-edited tree. The Lisp cache is not shared: each pi run has its own.
- **Never two compiles at once in one pi run**: they break each other. Tell pi to
  chain `just test` and `just lint` in one bash call (seen at preflight).
- **pi sandbox** (`implement`, confirmed): `just sbcl river foot jj doctrine
  socat jq date` present; no `nix`, no `stress-ng`. Unix sockets under `/tmp`
  and SBCL threads work, so PHASE-06 to PHASE-08's unit tests can run there.
  `XDG_RUNTIME_DIR` is empty, so `integration` and `perturb` cannot.
- **`just test` does not run under `judgement`** (seen in PHASE-01: the build stops at
  `t/session.lisp`). Tell an oracle to judge by reading, or to load the suites it needs.
- **pi sandbox has no time zone data** (confirmed): `date` and SBCL both answer
  UTC for every named zone. See PHASE-06.
- **pi limits**: 60 requests and 900 s a run. Split a change from its test
  fallout. A red run that writes fixtures and 14 tests at once reached
  the context ceiling (PHASE-06): split it. A run stopped at the ceiling has usually landed its work: check the
  tree, then continue the session. Read profiles cannot write files; take the
  answer from the reply.
- **pi's context ceiling is 280k**, and a session that reached it cannot be continued: start a fresh run.
  Give a writer line ranges for `t/restore.lisp` (2500 lines), `t/fixtures/wm.lisp` and `t/fixtures/restart-state.lisp`,
  and split its tests by file (seen in PHASE-02).
- **`pi_agent_wait`**: always name your run ids, or it answers other sessions' runs.
- **river's source** is outside pi's view. For PHASE-02, copy the files cited in
  design sec-2 (`Seat.zig`, `LayerShellSeat.zig`, `LockManager.zig`) from
  `~/.local/src/river` into `.doctrine/state/slice/033/`.
- **Background tasks** are enabled, so spawns wake their parent. Tell each charter.
- **Codex**: `gpt-6.2-sol` is listed. `gpt-6.3-astra` now supersedes the
  "strongest" tier (`gpt-6.2-astra`); this plan uses neither.
- **A host command over 180 s moves to the background** and goes on. If it breaks and restores a source file (a
  control), wait for its end and `cmp` before any commit; better, one control per call.
- **VCS**: jj. `jj st` before every commit; commit by explicit path
  (`jj commit -m … <paths>`), source first, then `.doctrine`. Never bare `jj
  commit`, `git stash` or `git checkout`. This replaces the skills' `git commit`.
- **Doctrine**: `doctrine slice phase 33 PHASE-NN --status …`;
  `record-delta 33 PHASE-NN --commit <sha>` after each `completed`;
  if another session committed during the phase, it refuses and names `--force` or a range;
  `slice verify-vt 33`.

### The main copy

Work in `/home/david/dev/orrery`. Other sessions are open in this repository.

- `src/commands/commands.lisp` has the **user's uncommitted edits** (keymap
  grouping, docstring indentation). No phase owns that file. Never commit,
  revert or reformat it. The host gate compiles it, so a failure there is
  reported, not repaired.
- Another session editing a file the current phase owns is an Interrupt.
- Landing (`just promote`, moving `main` or `stable`) is the user's.

## Per-phase loop (inside a charter)

1. **Phase sheet** via `/phase-plan`: tasks; design sections as line spans; the
   ledger rows for the phase (`grep -n 'PHASE-NN/' commitment-ledger.toml`),
   quotes copied in; STOP conditions.
2. Flip `in_progress`.
3. **Red**: pi writes tests. The sub-orchestrator sees them fail for the right reason.
4. **Green**: pi implements from pasted spans, named files and test names.
5. **Gate** on the host: `just gate`; also `just integration` where the phase's
   VA names it (01, 02, 03, 07, 08, 09).
6. **Verify**: one pi oracle over every EX, VT and VA, each with the command run;
   then `doctrine slice verify-vt 33`.
7. **Review**: one pi `judgement` run on the diff against the design span;
   findings on a fresh RV ledger, adjudicated by the sub-orchestrator.
8. **Repair** with pi, gate again, commit, flip `completed`, `record-delta`,
   notes and autonomy log, commit `.doctrine`.

Red and green can be two pi runs only if the red one adds the bare structs, slots and exports
first: otherwise a new test fails for an undefined symbol and shows nothing. Read pi's first
draft of the tests for cases that repeat each other, and send it back once (PHASE-01).

An oracle passes a clause such as "in one step" by reading the code. Ask it which test would fail (PHASE-03).

Fixtures that share string objects hide EQ for EQUAL, and fixtures in alphabetical order hide a sort: the review's
question about mutations found both (PHASE-04). Have the repair run prove each one, with a table of mutation and failing test.

Ask every review for two things pi otherwise skips: the mutation the tests would
miss, and duplication against existing helpers. Grep before defining a shared
test name.

## Checkpoint reviews

| after | scope | ask |
|---|---|---|
| charter D | PHASE-01 to 05 | Does `change-events` state the design's conditions and order? Is there one vocabulary table and one encoder, with nothing restating them? Are the two equalities and the fixtures unable to hide a dropped fact? Forward: what should the thread and the server reuse? |
| charter F | PHASE-06, 07, and the queue as used | Lock order and lock scope; who owns the socket at each step; every exit's cleanup; the stop's five steps. **Return a list of interleavings**, each marked: covered by a named PHASE-08 test, not covered, or impossible and why |

Tell Codex to read `quotient help leash`, run its own pi threads with `cwd` at the
repo root, check what they claim, and record on the RV ledger as it goes: it can
exit mid-turn. Ask before resuming a thread that the user may have open.

Correctness repairs land before the next phase. In-slice refactors that keep
design-named symbols go first in the next charter. Renames of design-named symbols
wait for audit. Uncovered interleavings from checkpoint 2 become PHASE-08 criteria
(append new ids).

If Codex is unavailable: two pi `judgement` threads with different briefs. For
checkpoint 2, add an Opus `capsule-worker`, since pi has missed the subtlest defect
in past reviews.

## Phases: how each goes wrong

### A · PHASE-01: title and app id; the saver's skip

| risk | catch |
|---|---|
| a fixture drops a new fact, so later tests prove nothing | EX-1 first, before any other test; control: drop one fact from `snapshot-with`, see the test fail |
| a title change writes the state file | EX-5, one case for each saved and unsaved fact |
| the decoder starts making `live-window-facts` | EX-2: saved text is the same whatever the new facts hold |
| recursion over trees in the new comparison | review: lists only, trees with `eq` |

### B1 · PHASE-02: the keyboard and the run

| risk | catch |
|---|---|
| `send-focus` clears `layer-focus` to "fix" the one-sequence lag | the design forbids it; EX-2's test; paste the design's reason into the brief |
| `focused-window` or an existing layer-shell expectation edited | VA-2, read by hand |
| `layer` true while locked | EX-1 order; a lock with a layer surface open |
| the startup load sends `config_loaded` | EX-5: posted before the hold is released, so it is in the first publish |
| helpers copied instead of moved | EX-7: one definition each |

Nothing in `manage`'s cleanup may recurse over data (`../017/design.md`, the publish point): `keyboard-focus` runs
there now, and `tree-windows` is iterative for it. Anything else added to `state-snapshot` or to a state subscriber
obeys the same rule.

### B2 · PHASE-03: the queue

Two commits. The `waitable` split is first, gate green, with **no test file in its
diff** (VA-1). The live saver runs on this code. Then `change-queue`. One waiting
loop in the file; a close wakes a waiting take.

### C · PHASE-04: snapshots to events

| risk | catch |
|---|---|
| the vocabulary stated twice (table, then a `case`) | review asks for it; a test iterates the table |
| attach and detach sent for an opened or closed window | EX-3 |
| `layout_changed` lists ancestors of a deep change | VA-1's control: whole-subtree equality must fail the deep-change test |
| silent changes tested by one case | EX-5: one case for each |
| position taken from the ordinal | a fixture with a gap in the ordinals |

Give pi the design's condition table, silent list and order verbatim. Split red into
two runs (conditions and order; containers and silent changes): this matrix will
exceed one run's ceiling.

### D · PHASE-05: the wire

- `*event-table*` (`src/model/events.lisp`) holds each nested shape, so `encode-field` needs four types more: `:time`,
  `:symbol` (lower case; a role or a rule), `(:item . fields)` (NIL is null) and `(:items . fields)`. It has a type `:objects`
  already, with no fields. `encode-item` does the fields. An event is `(name . facts)`, `field-value` takes keywords.
- A wrong type in the table shows only here (RV-184 F-7): assert a line with a `null` for each nullable field, and the times.
- Reuse `event-snapshot`, `event-changes` and `silent-changes` (`t/fixtures/events.lisp`). `stopping` has no pair: write its line by hand.
- `control.lisp` compiles before `events.lisp`: `parse-request` cannot read the table; the check of names goes in `events.lisp`.
- One encoder: `events.lisp` builds no JSON (VA-1), and `t/control.lisp`'s existing
  encoding tests pass unedited.
- `focus` in the `snapshot` line is the `keyboard` slot, not the saved history.
- null, false and the empty array are three different things in Lisp and one NIL by
  default. Test each field where the design says which.
- The time function takes the offset as an argument. Test +05:30 and -03:00; sign
  errors hide at whole positive hours.

`subscription-events` is NIL for every event, and `(unknown-event names)` answers the first unknown name: PHASE-06 filters by it, PHASE-07
answers `unknown-event` with it. `snapshot-line` and the JSON text helpers are in `t/events.lisp`; a second file that uses one moves it
to `t/fixtures/` (STD-003).

**Checkpoint 1 after this charter.**

### E · PHASE-06: the subscriber thread

| risk | catch |
|---|---|
| the offset test passes in pi with everything in UTC | use a POSIX rule, `TZ='CET-1CEST,M3.5.0,M10.5.0/3'`: it needs no zone files (confirmed for `date` without zone data, and for SBCL). Assert the two offsets are `+01:00` and `+02:00` as well as comparing with `date` |
| `TZ` set in the running image has no effect | confirmed: SBCL ignores `setenv` until `tzset` is called. Set it in a child process's environment, or call `tzset` and restore both |
| daylight saving left out | SBCL's `decode-universal-time` returns the zone **without** daylight saving, west-positive, with a separate flag. The offset needs all three facts |
| a FiveAM `is` inside another thread is lost | collect results, assert on the test's thread |
| cleanup order | EX-5: leave the list, then close the stream with `:abort`, then the socket. A test makes each step but the last fail |
| a lock held across a write | VA-1, read by hand |
| one offset for a whole line | `(event-line event instant offset-at)` takes a function from an instant to its offset, whole minutes east of UTC. PHASE-06 writes that function |
| a newline forgotten or doubled | `event-line` answers text with none, as `encode-reply` does; the writer adds it |
| a test acts before the subscriber's thread waits | `waiting-thread` and `call-with-waits-on` in `t/handoff.lisp` show the wait with no sleep. The first use in another test file moves them, and `result-of`, to `t/fixtures/` (STD-003) |

From checkpoint 1 (RV-186), for this charter and the next:

- **Reuse**: `change-queue-take`, `change-events`, `event-line`, `write-reply-line` (`src/session/control.lisp`: text, a newline,
  the write deadline), `parse-request`, `unknown-event`, `add-state-subscriber` and `remove-state-subscriber`.
- **From PHASE-06**: `(make-subscriber :server :socket :stream :queue :events)`, then `(start-subscriber subscriber)` inside the hand-over's one hold of the
  server's lock: it starts the thread and adds to the list. Clear the served-connection slot after it, in the same hold. If it signals, the list and the slot are as they were and
  the accepting thread still owns the socket. The state subscriber queues `(list (clock-instant) old new)`. `control.lisp` is compiled first: it calls
  functions of `subscribers.lisp`, and no accessor. The stop must not hold the lock while it joins a subscriber: `remove-subscriber` takes it.
- **Fixtures from PHASE-06** (`t/fixtures/subscribers.lisp`, `waiting.lisp`, `control-socket.lisp`): `with-subscriber-fixture`, `run-to-end`, `check-left-behind`, `title-change`,
  `blocking-change`, `call-with-connected-pair`, `waiting-thread`.
- **The first close stands.** The thread's cleanup closes its queue as `:ended`. That must not replace an earlier `:finishing` or
  `:overflowed`: always go through `change-queue-close`, never set the slot. Act on the reason the take answered; do not read it
  again after the cleanup.

50 runs in a row (VA-2): loop the suite in one image and compare the thread count
before and after, so a leaked thread shows.

### F · PHASE-07: subscribing and the stop

The heaviest phase. Three commits: EX-1 (`answer` takes a parsed request, no
behaviour change); the fixtures; then the behaviour.

| risk | catch |
|---|---|
| deadlock or a recursive-lock error in the hand-over | `stopping-p`, `served-connection` and its setf each **take the server's lock themselves**. Inside the one hold, read and set the slots directly |
| the accepting thread closes a socket it has handed over | VA-1; the cleared slot decides it |
| the WM fixture's stubs end before its threads do | `call-with-definitions` swaps function definitions for the whole image. Join every thread before it returns |
| the fixture binds `*wm*` with LET, and other threads do not see it | use the global (`with-saved-values`) |
| two river stubs | EX-2: `called-in-wm-during-manage` is rewritten on the new fixture |
| helpers moved and edited at once | EX-2 says unchanged; review the move as a move |
| the state subscriber does I/O or unwinds | EX-4, VA-1 |
| a cleanup's `:ended` hides why the queue closed | close only through `change-queue-close`; see charter E, From checkpoint 1 |

If the WM fixture will not stay small, the plan allows `with-session` in the
integration suite, at a cost in time. The sub-orchestrator decides that and logs it.

**Checkpoint 2 after this charter.**

### G · PHASE-08: failures and races

| risk | catch |
|---|---|
| a race test that sleeps | EX-2: force the order by holding the WM thread |
| a wrongly started thread cleans up before the test looks | EX-2's second test runs under a held restore and looks before the release. Paste `plan.md`'s "race that hides itself" into the brief |
| tests green without the code they guard | VA-1's controls, each run and restored byte-identical (`cmp`) |
| the stall test uses a clock | EX-4: show what `publish-state` does |

From PHASE-07, for this charter:

- **Fixtures**: `with-running-wm` (`t/fixtures/running-wm.lisp`), `with-event-stream`, `call-with-event-streams`, `next-event`, `read-events-to-end`, `await-subscribers`, `change-title`,
  `wm-state-subscriber-count`, `with-clock`. `with-held-wm` is still in `t/control-headless.lisp`: move it. It uses `in-wm`, of the integration system.
- `change-title` returns after the publish has reached every state subscriber. The recorder of `with-saved-wm` is called **before** the control socket's, so waiting for the recorder is not enough.
- `with-running-wm` drops a request for a sequence that is still unserved when its body ends. Inside it, a WM thread that a call holds must be released before the body ends.
- `a-thread-that-cannot-start-leaves-nothing-behind` exists; add the threads and open sockets of EX-1 to it.
- **Order two steps of a stop** by wrapping a function (`call-with-definitions`): `finish-subscribers`, `hand-over` and `join-accepting-thread` are each one call.
- **Controls without touching a file**: read the function's form from the source, swap one expression, compile it into the running image, run the suite, compile the original back. Twenty took 4 minutes.
  Put one control that changes nothing in the list: it must be green, or the others show nothing.
- **Loop the suite before the review**: a green gate hid a defect that 46 of 50 runs had.
- `notes.md` § PHASE-07 lists the interleavings that no test holds.

From checkpoint 2 (RV-195): EX-8 to EX-12, VT-4, VT-5 and VA-3 are new. I-numbers are those of
`.doctrine/state/slice/033/cp2-1.md`, which is not committed.

| interleaving | criterion |
|---|---|
| I2, I3: a stop with a subscribe in flight, within and past the bound | EX-2 |
| I4: a hand-over just before admission ends | EX-9 (a) |
| I6: no WM, no answer, a failing add | EX-1 |
| the WM ends during a subscribe's call | EX-8 |
| I7: a subscriber ends between the stop's copy of the list and its close | EX-9 (b) |
| a subscriber leaves after the bound, before the last hold | EX-9 (c) |
| I10: a slow and a prompt subscriber at a stop | EX-10, a second subscriber in EX-3's test |
| I12: a publish after the queues closed | EX-3 |
| I14: a client that leaves, under a live WM | EX-5: count the state subscribers after the next publish too |
| I15: a client that sends more, or closes its sending side | EX-11 |
| I17, the stop's variant | EX-3 |
| I18: a stalled reader | EX-4 |
| I23: a freed place | EX-5 |
| I24, with the restore at `:applying` | EX-7; `t/restore.lisp`, about line 2107, interrupts one |
| the lock held over a slow request | EX-12 |
| I8, I9, I11, I25 | no test: `notes.md` § Checkpoint 2 |

- EX-4: that the WM thread only puts must show that it works out no event and encodes none. Checkpoint 2 added both to the state
  subscriber and no test failed. Record the thread on which `change-events` and `event-line` run.
- EX-9: a wrapper must not wait for what its own caller holds. In (a), `stop-admission` tells that it was entered before it calls the real one, which needs the lock
  that the hand-over holds. In (b), the subscriber's own cleanup calls `change-queue-close` too, with `:ended`: let that through. Make the subscriber end by itself with a
  client that has gone and one more change put.
- EX-8: key the wrapped `await` by thread; a test's own call waits there too.
- EX-11: on Linux, closing a local socket that holds unread octets gives its peer ECONNRESET after the lines already sent, not an end of file.
  `read-lines-to-end` takes both.
- EX-12: with long deadlines the stop waits for the accepting thread as long as they are. Close the slow client before the server stops.
- An interrupted stop can be made again: the server is marked as stopped (`control-server-device` NIL) only at the end of its waits, just before its listener is closed.

VA-2 (100 runs, then 20 with every core busy) is the host's and the
sub-orchestrator's. The machine has 32 cores and is the user's desktop. For load,
start one plain shell loop per core, record their pids, and kill those pids only. A
single failure in the 120 runs is a defect to diagnose, never a retry. An Opus
`capsule-worker` is justified here after two failed attempts.

### H · PHASE-09: real river, docs, perturb

- The headless test derives its expectations from the script, and the time per
  context from the lines alone. No test pins that `main` loads the init file before it releases the hold
  (RV-181 F-1): if the test starts orrery through `main`, check `config_loaded` in the first snapshot. Opening and closing the trailing blank context sends
  events too: expect them.
- Docs: a pi run compares `docs/control-socket.md` with the event table, name by name.
- From PHASE-08: a `snapshot` line holds every title, so a very long title makes every later subscriber's first line long. Give a headless test short titles, and the server its default deadlines.
- From PHASE-08: a change to the value that is there already publishes nothing. A step of the script that repeats a name or a title gives no event, and a test that waits for one hangs to its timeout.
- From PHASE-08, for the docs: a client may close its sending side (`socat` does) or send more after its subscribe: it gets every event, and no answer to the rest. If it sent more, the connection ends in a reset after the last line, not in an
  end of file (Linux). A client that stops reading is dropped after the write deadline, or once its queue overflows.
- Reuse `next-event`, `read-event-names`, `with-event-stream`, `stop-and-report` (`t/fixtures/subscribers.lisp`) and `with-steps-before` (`t/fixtures/waiting.lisp`). `.doctrine/state/slice/033/loop.lisp` and `controls.lisp`, run by
  `lisp.sh` there, loop a suite and run a control without touching a file (scratch, not committed).
- pi writes tests twice as long as needed, even with a length given. Plan to shorten them by hand, then loop them: both PHASE-07 and PHASE-08 had a fault that a green gate hid.
- `just perturb` in full runs both suites: start it in the background, as a host command over 180 s moves there anyway.
- Full `just perturb` on the host (POL-002).
- **EX-4 and VH-1 are the user's.** They need the new build in the user's session, so
  the user's promotion too. Finish everything else, leave VH-1 open, and put the
  `socat` command and the list of things to try in the morning report. The unlock's
  result goes on ISS-039.

## Negative controls

Break the rule, see the named test fail, restore byte-identical, record it in the notes.

| phase | control |
|---|---|
| 01 | a fixture that drops one new fact; the saver without its `same-saved-state-p` test |
| 02 | `keyboard-fact` with layer before locked; `send-focus` clearing the slot |
| 03 | a second close that replaces the first reason |
| 04 | containers compared by whole-subtree equality (VA-1) |
| 05 | `focus` read from the saved history |
| 06 | leaving the list last instead of first; the offset without daylight saving |
| 07 | the state subscriber left in place when its queue is closed |
| 08 | the hand-over without its stopping check; a failure that does not close the queue (VA-1) |

## Autonomy envelope (beyond `/super-orchestrator`'s defaults)

- **Decide, log, continue**: phase sheets; a VT's path or keywords; fixtures; a slip
  in a design symbol or path; `orrery.asd` order; the `with-session` fallback; splitting
  a phase's commits; criteria added from checkpoint 2.
- **Defer** (`doctrine backlog new`, or an autonomy log line): anything outside the
  phase's files; the governance edits in design sec-7 "For reconcile"; events for
  IMP-159; the `orrery` command's subscribe mode (IMP-156); fixing ISS-039.
- **Interrupt**: an event, field, error or limit the design does not name; any change
  to what orrery sends river; a change to the state file's format; I/O or a wait on the
  WM thread; relaxing a negative control; a change to `main`'s shutdown order;
  a race that stays unexplained after an Opus attempt; a phase failing twice.

PHASE-03 is the only phase that depends on no other. If any other is parked, finish
PHASE-03 if it is still open, then stop.

## Hand to `/audit` with

All phases `completed`, bar the user's VH-1; gate, integration and full perturb green
on the final tree; the negative controls run; both checkpoint ledgers concluded; every
existing test that was rewritten, listed by phase; the suite times before and after; the
autonomy log; VH-1's instructions; the tip for the user to land.

## Rulings

- Plan accepted by the user, 2026-12-15.
- Sketch accepted by the user, 2026-12-15, with: main copy, no workspace; two Codex
  `gpt-6.2-sol` checkpoints, after charters D and F; on an escalation, notify, park the
  phase, continue only what is independent. Halt before audit.

- **Reviews after checkpoint 1 (user, 2026-12-16; this run only, not a standing rule)**: no more Codex once the RV-186
  verification in progress on that date ends. DeepSeek, through pi `judgement` runs,
  takes its place: checkpoint 2, and any further round on RV-186. Checkpoint 2 is two
  pi threads with different briefs. This replaces every later mention of Codex here.
  The user topped up the DeepSeek balance.

## Run log

One line per phase: commit, gate, oracle, review, repairs, pi cost.

- Baseline (2026-12-15, `78469e22` plus the user's edits to `commands.lisp`): gate
  15854/15854, lint 0, unit suite 6.2 s; integration
  1162/1162, 90.3 s, over its 75 s budget (advisory).
- PHASE-01 (`cb7c02a1`): gate 16155/16155, lint 0; integration 1162/1162, 91.0 s; oracle: two gaps (a
  focus entry's context id, VT-1 keywords), both fixed; review RV-180: 8 findings, 6 fixed, 2 nits tolerated;
  5 pi runs, about $0.30; no Claude spawn.
- PHASE-02 (`5bd72527`, `52ee93c3`): gate 16295/16295, lint 0; integration 1162/1162, 90.9 s; oracle: no gap; review
  RV-181: 8 findings, 5 fixed, 2 tolerated, 1 left to PHASE-09; 7 pi runs, $0.71; no Claude spawn.
- PHASE-03 (`27f374f0`, `6bf52c00`): gate 16321/16321, lint 0; integration 1162/1162, 90.1 s; oracle: no gap in the code;
  review RV-182: 6 findings, 4 fixed, 2 tolerated; 8 pi runs, about $0.17; no Claude spawn.
- PHASE-04 (`4a7482ff`): gate 16462/16462, lint 0; integration not run (nothing calls it); oracle: 2 gaps, both fixed and
  judged again; review RV-184: 8 findings, 6 fixed, 2 tolerated; 8 pi runs, about $0.67; no Claude spawn.
- PHASE-05 (`17b1e1d1`, `b7ee1562`): gate 16669/16669, lint 0; integration 1162/1162, 90.4 s; oracle: 1 gap, in the plan, fixed and
  judged again; review RV-185: 10 findings, 6 fixed, 3 tolerated, 1 to IMP-164; 5 pi runs, about $0.47; no Claude spawn.
- PHASE-06 (`cd14b714`, `34f3a36b`): gate 17198/17198, lint 0; integration 1162/1162, 90.9 s; oracle: nothing unmet, four clauses without a test, all now held; review RV-192:
  7 findings, 4 fixed, 3 tolerated; 50 runs clean, and 50 under load; 6 pi runs, about $0.62; no Claude spawn.
- Checkpoint 1 repairs (`c7eadbb1`, `a064f346`): RV-186, 6 findings: 2 fixed, 1 a documented limit (PHASE-09/EX-5), 3 tolerated (one
  with IMP-165); gate 16696/16696, lint 0; integration 1162/1162, 90.5 s; 2 pi runs, $0.12; no Claude spawn.
- Checkpoint 1 repairs, second pass (`3944a471`): RV-186 F-1, F-7, F-8 fixed by one rule; gate 16922/16922, lint 0; integration 1162/1162, 90.6 s;
  3 pi runs, $0.16, two lost to an empty DeepSeek balance; one Opus (attack on the state table), one Sonnet (tests).
- PHASE-07 (`a3d7bd2d`, `340b64ab`, `cf617b1e`): gate 17307/17307, lint 0; integration 1162/1162, 90.8 s; both new settings perturbed green; oracle: nothing unmet, two clauses left to PHASE-08's tests; review RV-193: 9 findings,
  4 fixed, 5 tolerated; 50 runs clean, 20 more under load; 5 pi runs, about $0.49; no Claude spawn.
- Checkpoint 2 (`88bd6a0e`, `6f2ef836`): RV-195, 5 findings: 3 fixed, 2 to PHASE-08 (EX-8 to EX-12); gate 17322/17322, lint 0; integration 1162/1162, 90.6 s; 50 runs clean; 3 pi runs, about $0.06;
  no Claude spawn.
- PHASE-08 (`31608419`, `4bf06968`, `d607f6aa`, `ee39a245`): tests only, no defect in the source; gate 17480/17480, lint 0, unit suite 8.8 s; integration 1162/1162, 90.8 s; 100 runs and 20 under load clean; every control fails its test; oracle: nothing unmet, three
  clauses partly, judged; review RV-196: 8 findings, 3 fixed, 5 tolerated; 5 pi runs, $0.48; no Claude spawn.
- PHASE-09 (`0be7e367`, `cb143f94`, `25e19d30`, `b8293233`): tests and documentation only; gate 17480/17480, lint 0; integration 1199/1199, 92.1 s; full perturb `all: pass`, after one failure in a test race older than the
  slice, now repaired; `verify-vt` 27 of 27; oracle: one clause partly (time per context, judged); review RV-197: 7 findings, 5 fixed, 2 tolerated; ISS-043 filed; 6 pi runs, $0.30; no Claude spawn. EX-4 and VH-1 open.
