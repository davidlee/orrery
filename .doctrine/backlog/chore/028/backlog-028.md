# CHR-028: Integration suite over its 75 s budget after SL-017 and SL-018 headless cases

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

- SL-031 (2026-12-14, RV-155 F-6): 86.5 s on the landed tip `2fb3e366` (86.8 s at SL-031 PHASE-06). SL-031 changed no integration test.

## Task: investigate a compositor simulator (user, 2026-12-16)

Find out whether a simulated river could stand in for the real one, so that most
headless tests need no compositor. Questions to answer:

- Where to cut: behind the request functions orrery calls, or a server that
  speaks the Wayland protocol on a socket.
- What it must model for the present tests: manage and render sequences and
  their order, window and seat events, focus, stacking, and pointer operations.
- Which integration tests could move to it, and the time that saves.
- How to keep it true to river: for example, run a few scenarios against both
  and compare. A wrong simulator gives green tests for broken behaviour.
- Which tests must stay on the real river.

The result is a recommendation with a cost, not the simulator. CHR-027 has the
companion task: an audit of WM tests that could be pure.

## Findings: simulator investigation (2026-12-16)

Proposal, not yet agreed: run the suite in several processes for speed; do not
build a simulator for speed.

### Measured

- `scripts/time-tests.lisp`: 183 tests, 92.6 s. CPU for the whole run, load
  included, was 35 s: most of the time is waiting.
- The largest wait is `call-in-wm-settled` (t/headless.lisp), 23.5 s: it polls
  every 0.25 s until no manage sequence has finished.
- Tests split over processes, each test with its own river as now:

  | processes | slowest process | wall, with nix and load |
  |---|---|---|
  | 1 | 93 s | 101 s |
  | 6 | 16 s | 23.5 s |
  | 12 | 9 s | 17 s |

- Trap: processes that start with a stale fasl cache compile into it at once,
  and some die ("Couldn't load ...fasl: file does not exist"). Compile once
  first. An edit to a source file during the start can still cause it.
- Memory was not measured (see ISS-027).
- `release-restore-hold-requests-a-sequence-of-an-idle-wm` can race: it sees the
  hold released inside a manage sequence, then at once reads a count that rises
  when the sequence ends. It failed in several instrumented runs, serial ones
  too, and in 0 of 20 plain runs.

### What a simulator could take over

Classes by what a test's assertions depend on (pi census; not all checked):

| class | tests | seconds | could move |
|---|---|---|---|
| river or client behaviour itself | 43 | 38.7 | no |
| sequences and windows | 24 | 18.1 | yes; chrome tests also need surfaces and buffers faked |
| orrery's reaction to input | 18 | 10.4 | yes |
| no compositor behaviour (mostly the control socket) | 92 | 18.3 | needs no simulator; much of the time is deadlines |
| separate processes | 6 | 7.0 | no |

So at most 28.5 s of 92.6 s, less what stays to check the simulator against
river.

### Where to cut

- Behind the request functions: the seam exists. `call-with-running-wm`
  (t/fixtures/running-wm.lisp) already stubs the requests and runs one `manage`
  for each `manage_dirty`. It sends no events back and never renders.
- A Wayland server on a socket: rejected. It needs a server-side protocol
  binding, and real clients would need xdg-shell, shm and seats as well.

## Agreed (user, 2026-12-16)

1. `just integration` compiles once, then splits the tests over processes, with
   one combined report.
2. `just perturb` uses the same runner, once its memory use is measured.
3. Fix the race in `release-restore-hold-requests-a-sequence-of-an-idle-wm`.

The simulator is left to CHR-027's audit.

Also needed: a standard (STD) that outlaws waiting in tests for a guessed span
of time to lapse, by polling or sleeping, rather than for an event. Known case:
`await-manage-quiet`, which takes 0.25 s without a manage sequence to mean that
the WM is idle. To settle when writing it: tests whose subject is a deadline,
and `wait-for`, which polls for a condition.

## Done (2026-12-16)

`run-suite` (t/run-suite.lisp) loads once, then forks 6 processes
(`*suite-workers*`) that each take the next test as they become free
(t/workers.lisp). Forking, not starting 6 Lisps, means that nothing compiles
twice, so the fasl trap above is gone. An image with other threads, such as a
REPL's, cannot fork and runs the suite in one process.

| | before | after |
|---|---|---|
| `just integration`, suite | 92 s | 16 s (three runs, all green) |
| `just integration`, wall | 101 s | 23 s |
| `just perturb`, wall | about 90 s (IMP-087) | 31.5 s, pass |

- Same 1203 checks, split or serial. A failed check and a worker that dies both
  fail the run, and the test is named.
- Peak memory, sampled: 1.8 GB for integration, 1.2 GB for perturb.
- The budget is now 25 s.
- The restore-hold race is fixed: the test waits for the count to rise.

Open: the standard on timed waits (above). `just test` is 9-10 s against its
5 s budget, which is CHR-027.

## Starting points for the standard on timed waits

From a grep of `t/` on 2026-12-16, not a full audit:

- **A guessed span taken as an event:** `await-manage-quiet` (t/headless.lisp),
  under `call-in-wm-settled`, `in-wm-settled` and `tile-two-windows` (46 uses),
  and `(sleep *manage-quiet*)` (t/arrangement.lisp). Shortening the span is not
  a repair: river waits up to 100 ms for clients to answer a configure
  (`manageFinish`, river's WindowManager.zig), so a quiet spell under that can
  fall inside a sequence. What event says that the WM is idle is open.
- **Proof that nothing happens:** a check that an event does not come has no
  event to wait for. Candidate answer: cause a later event that must come after
  it, and check the order.
- **A bounded poll for a condition:** `wait-for` and `is-eventually`
  (t/fixtures/waiting.lisp), 162 uses, every 0.05 s. They end when the condition
  holds, so they do not guess; whether the standard allows them is open.
- **Time as the subject:** deadline tests in t/control-headless.lisp,
  t/saver.lisp and t/subscribers.lisp. `with-clock` (t/fixtures/waiting.lisp)
  replaces the clock for WM code; the socket and saver deadlines wait on real
  time.
- **Guard for a tool's defect:** `gesture` has wtype sleep 100 ms first, or
  river drops the first key (memory: wtype drops the first key).

Every other `(sleep` in `t/` is unclassified. STD-001 to STD-003 are the models
for form and level.

## Finding: an event that replaces `await-manage-quiet` (2026-12-16)

Tried as a throwaway override of the test support, not landed.

The WM is idle when, after a render sequence closes, two `wl_display.sync`
replies come in turn and no sequence began between. Why this is proof, read from
the sources:

- river starts a sequence only from an idle callback of its event loop, or as
  the next step of an open one (WindowManager.zig: `dirtyIdle`, `renderFinish`).
- libwayland-server 1.26 runs idle callbacks at the end of the pass that read
  the request, and flushes replies after that (`wl_event_loop_dispatch`,
  `wl_display_run`). So the second sync reaches river after any sequence it owed
  has started, and `manage_start` comes before the second reply.
- river's 100 ms wait for a client's configure lies inside an open sequence, so
  it cannot be taken for idleness.

It does not prove that a client will do nothing later; the quiet spell did not
either.

Two conditions on the code:

- Send the syncs from the WM thread: the binding's proxy table has no lock.
- The posted item must wait until the caller's `manage_dirty` is sent, or that
  request can start a sequence after the proof. `in-wm-settled` must start the
  proof in the caller's own sequence: one more sequence, hence one more render,
  fails `chrome-failures-are-contained`.

| | quiet spell | event |
|---|---|---|
| suite, serial | 94.0 s | 63.5 s (mean of 2) |
| suite, 6 processes | 16 s | 10.7-11.7 s (8 runs) |
| one wait | at least 250 ms | 1.1 ms mean (122 waits) |

All 1203 checks passed in every run.

Seen on the way: the generated `wl-callback-destroy` calls an undefined
`destroy-proxy` in the generator's package. `wayland-destroy` works. Filed as ISS-047.

## Settled for the standard (user, 2026-12-16)

1. A bounded poll for a condition (`wait-for`, `is-eventually`) is allowed when
   the condition is the very thing the test needs and the time limit only
   decides when to fail. A condition that measures time ("nothing changed since
   the last look") is not. A signal (semaphore, thread join) is preferred where
   one exists.
2. To show that something does not happen, wait for an event that proves the
   chance has passed: a later event on the same path, or proof that the code is
   blocked (`waiting-thread`). This is the expected way, not an absolute rule: a
   weaker check is allowed when a comment beside it says why it is sufficient, or
   preferable for another reason (complexity, upkeep, run time). Evidence is not
   given up without good cause.
3. Where time is the subject, in order of preference: test the decision with a
   supplied time (`with-clock`); let a short real timer run, wait for what it
   does, and check only that it was not too early (an upper limit is a generous
   guard against a hang); a short sleep may play a slow participant. Anything
   else needs a stated reason.
4. Level `default`. The idle proof is built now; the other sleeps are IMP-173.

Also asked for: test with river, end to end, only what pure functions or unit
tests cannot show. Test plans heavy on end-to-end tests have given no reason
for them. This is a standard of
its own, STD-005, also at `default`. The standard on timed waits is STD-004.

## Idle proof built (2026-12-16)

`call-in-wm-settled` (t/headless.lisp) uses the event above; `await-idle-after`
replaces `await-manage-quiet`, and `*manage-quiet*` is gone. Two new tests in
t/arrangement.lisp cover it: it outlasts a chain of owed sequences (a version
with one sync, or none, fails), and it adds no sequence.

- Integration: 10.7-10.8 s in eight runs, was 16 s; 17.0-19.4 s in eight runs
  with two busy loops for each core. 185 tests, 1207 checks, all green. `just
  gate` and `just perturb` pass.
- `chrome-failures-are-contained` had a race of its own, which the quiet spell
  did not prevent: 7 of 40 runs failed under load on the old code. `in-wm`, used
  only to read the live keys, asked for a render that could come before the next
  fault was armed. Repaired: 0 of 60.
- Not explained: `session-script-exits-when-river-dies` failed once ("orrery
  outlived river by 20 seconds") while the host was heavily loaded. It does not
  use the idle proof. 0 of 15 under load since, on the old code and the new.

Trap: `in-wm` returns before its sequence has rendered. A test that reads
through it and then depends on there being no render must use `in-wm-settled`, or
read in a sequence it needs anyway.

## Closed (2026-12-16)

The user accepted STD-004 and STD-005 at `default`. Left open elsewhere: the
other sleeps (IMP-173), the binding's destroy functions (ISS-047), the unit
suite's time and the audit of tests that could be pure (CHR-027).
