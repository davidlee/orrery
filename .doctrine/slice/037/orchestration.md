# SL-037 orchestration sketch

A working note for the seat that drives this slice to audit. **Not a contract.**
`design.md` and `plan.toml` outrank it. Change it as the run teaches you
something. Durable lessons go to `notes.md`, not here.

Written 2026-12-16 at `14461330`: design locked (revision 65), plan reviewed, slice `ready`,
0/6 phases. Agreed by the user the same day; see Rulings.

| | |
|---|---|
| plan | `plan.toml` (6 phases, in order) · `plan.md` (read § Sequencing and § Notes before any charter) |
| design | `design.md` (locked; the authority for every criterion) |
| binding rows | `commitment-ledger.toml` (186 rows; `satisfied_by` names the phase) |
| run log | `notes.md` (`## Implementation run`, `## Review passes` and `## Autonomy log` go there) |
| precedent | `../035/orchestration.md`, and `../035/notes.md` § Review passes: same shape, same machinery |

## What is hard about this slice

1. **Threads** (PHASE-03). A race passes every test on a quiet machine. The start failures, `tear-down` and
   `make-reporting-thread` have no prototype behind them.
2. **Tests that prove nothing** (PHASE-04, PHASE-05). A test of a moving strip passes just as well over a strip at
   rest. A river test that asks for a manage drives the slide itself, and passes with a broken ticker.
3. **The order of events within a sequence** (PHASE-05). A drag can start and end without render seeing it.
4. **Two plans of one cell** (PHASE-04). A reader that takes the wrong one, target or frame, is wrong only
   while a strip moves.

The design itself is the smaller risk: a prototype ran it on river, with both suites green. So the effort goes to negative
controls, to the thread code, and to who reads which plan.

## Shape: super-orchestrator, five charters, mostly pi

```
seat (Opus, /super-orchestrator)     hand-backs, escalations, morning report
  └── sub-orchestrator (Opus)        1-2 phases; sheets, gates, commits, doctrine
        ├── pi `implement`           red tests, green code, repairs
        ├── pi `judgement`           per-criterion oracle; review of the diff
        ├── Opus capsule-worker      review of PHASE-03's threads; a diagnosis two attempts missed
        └── Sonnet capsule-worker    only after pi fails twice
  Codex gpt-6.2-sol                  one checkpoint review, before the slide is switched on
```

| charter | work | rows | weight | why grouped |
|---|---|---|---|---|
| A | PHASE-01, PHASE-02 | 73 + 11 | medium + small | pure functions, then a small fix; both without motion in the WM |
| B | PHASE-03 | 31 | medium, subtle | the thread; alone, so that its review has room |
| C | PHASE-04 | 63 | heaviest | render, readers, chrome, river; may hand back at a seam |
| D | PHASE-05 up to EX-9 | 30 | medium, subtle | the drag rules; the slide is still off by default |
| — | **checkpoint** (Codex) | | | the last point before every strip slides |
| E | repairs, PHASE-05/EX-10, PHASE-06 | 12 | small | switch on, then documents and closing runs |

(Rows are ledger rows that name the phase; some name two.) PHASE-05 stays `in_progress` across the checkpoint; its last
commit is EX-10. Serial throughout.

SL-035 took about three and a half hours for charters like these, on 279 rows. Expect two and a half to four
hours here.

## Where: the main copy

`/home/david/dev/orrery`, jj workspace `default`, on the line ahead of `main`.

- **Before each phase**, `jj diff --stat` (the plan's last EN). Others' uncommitted `.doctrine` files are normal:
  `slice/026/slice-026.toml` is one now. If another session has changed a source file the phase edits, stop and
  escalate. Do not move to a workspace unasked.
- **SL-035 is audited** (RV-222, concluded 2026-12-16); its source repairs are committed (`5365b3bf`, two docstrings). Its
  reconcile and close edit specs and records, not source. SL-036 is still in design. Other sessions' commits that land
  between phases are fine: run the gate again and go on.
- **Promotion is the user's, and is safe after any phase** (`plan.md` § Sequencing), since the slide is off by default
  until EX-10. The exception, between PHASE-04 and PHASE-05: a strip whose root sets `:duration` by hand can drop a swap
  on the wrong tile. **Tell the user when PHASE-04 ends** (push notification, one line).

## Machinery

- **Host gate** (authoritative): `nix develop -c just gate`. Baseline at `14461330`: 19422 checks, 0 lint warnings.
  `nix develop -c just integration`: 186 tests, 1217 checks, 18 s. Cheap, so run it at the end of every phase.
- Send output to a file and read the exit code, not a pipe. A green unit run prints a compile error on purpose.
- **Never run a host gate while pi compiles or edits.** Two compiles at once break each other.
- `just perturb` once, in PHASE-06, when the machine is quiet. Its logs are in shared `/tmp`. Under load a timing
  test can miss (`mem.fact.orrery.perturb-16way-timing-flake`): rerun the failing row alone before believing it.
- After an edit to `src/packages.lisp` the first `just lint` can show 2 warnings and the next 0 (ISS-040). Only a repeat counts.
- **Controls** run in a copy of the tree, as SL-035's later phases did, so the working copy never holds a
  broken rule. In the working copy, restore byte-identical, `cmp`, then `touch`
  (`mem.fact.orrery.asdf-mtime-negative-controls`).
- A `let` of a special that has no `defvar` yet binds it lexically (memory `mem_01a244663f2670819a8f94f25d8801c3`): land the bare slots and
  stubs with the red tests.
- **pi**: probed at preflight; results in `notes.md` § Implementation run. `implement` runs `just test` and `just lint`, but
  each run starts with an empty fasl cache: its first lint fails (ISS-040) and only the second counts. `judgement` is
  read-only. Policy caps: 280k context, 900 s; 60 requests in SL-035.
- **Every `implement` brief** names the recipes it may run; forbids `integration`, `perturb`, `style-independence` and
  all VCS commands; asks for an answer by request 40; gives line ranges. Over 3700 lines: `t/plan.lisp`,
  `t/properties.lisp`. Over 1200: `t/rules.lisp`, `t/restart-state.lisp`, `t/drag-session.lisp`, `t/headless.lisp`,
  `src/model/plan.lisp`. Three of SL-035's runs were lost to whole-file reads.
- **`judgement` briefs** give exact ranges and "answer by request 22".
- pi sees only the repo: hand it diffs and specs under `.doctrine/state/slice/037/`.
- **The prototype is not a draft.** `research/raw/` is readable by pi. Briefs say: do not open it. The
  sub-orchestrator may take test cases and expected numbers from there, never code or names.
- **pi's habits, from SL-034 and SL-035**: right first time on green; red tests twice as long as needed, with
  repeated helpers. Expect to fold them by hand. Where the green is smaller than its brief, the sub-orchestrator writes it.
- **`pi_agent_wait`**: always name your run ids, or it answers other sessions' runs.
- **Codex**: one use, at the checkpoint. Models listed 2026-12-16; `gpt-6.2-sol` is current for its tier. It can exit in
  mid-turn with nothing on the ledger: resume its thread, and brief it to record findings as it goes.
- **Background tasks** are enabled: a spawn wakes its parent when it ends. Spawn depth is unset.
- **VCS**: jj. `jj st`, then `jj commit -m … <paths>`, source first and `.doctrine` separately. Never bare `jj commit`,
  `git stash` or `git checkout`. This replaces the skills' `git commit`.
- **Scripts**, in `.doctrine/state/slice/037/` (gitignored), from charter A: `gate.sh LOG [RECIPE]` runs a host recipe and prints the counts and failures;
  `waitrun.sh RUNID...` waits for pi runs; `controls.py COPYDIR pN [NN...]` runs the table in `pN_controls.py` in a copy of the tree, so that pi can read
  the tree meanwhile; `rv.py` writes a whole review ledger; `p1-common.md` holds the rules for pi's tests. Foreground commands move to the background
  after 120 to 180 s.
- **`controls.py` is bounded** (300 s a control) and says `TIMED OUT` or `NO RESULT` when the suite did not finish; neither counts as caught. Several copies can run at once, with other
  numbers each. Bound every background wait: a control hung for hours in charter B.
- **A test's wait needs one deadline for the whole wait**, not one for each event: a runaway thread keeps events coming. `await-action` in `t/ticker.lisp` does it. PHASE-04's tests can use its `with-ticker`,
  and `with-clock (motion-instant ...)`.
- **A wait can end early or look twice**: `get-internal-real-time` moves in steps (1 ms here). Compare `action-runs`, not raw logs.
- **Stubs first, by the sub-orchestrator**: with the stubs and exports in place pi edits test files only. Its reds were right first time, three of three.
- **`record-delta`**: a completed phase records every commit since it began, others' included. Name the range, or `--commit S --force` for a single commit.
- **Tests of a moving strip**: `t/motion.lisp` opens with the fixture. `with-slide` is a strip 480 px from rest, checked; `frame-after` and `next-frame` render; `is-drawn-at` checks what was sent and the handoff. PHASE-05
  can use them with `grabbed`, `press-work` and the rest of `t/fixtures/drags.lisp`. `river20.sh RUNS on|off SECONDS` repeats the river test; `p4copy.sh` runs the unit suite with a green patch in a copy.
- **All test files share one package**: a helper whose name another file has breaks that file's tests. `rg` the name first, and tell pi to.
- **New ids**: let the CLI allocate; other sessions create records too.

## Per-phase loop (inside a charter)

1. **Phase sheet** via `/phase-plan`: tasks, design sections by heading, the quotes of the phase's ledger rows.
2. Flip `in_progress`.
3. **Red**: pi writes the tests with the bare slots, stubs and exports they need, so that each fails for its own reason.
4. **Green**: pi, from pasted design text and named functions, or the sub-orchestrator where that is shorter.
5. **Gate** and integration on the host.
6. **Controls** (below).
7. **Oracle**: one pi `judgement` run over every EX, VT and VA: which test fails for each clause? Then
   `doctrine slice verify-vt 37`.
8. **Review**: one pi `judgement` run on the diff: name the mutation the tests would miss, and any copy of an
   existing helper. Findings go on a new RV ledger; the sub-orchestrator judges them.
9. Repair, gate, commit, flip `completed`, `record-delta`, notes, autonomy log.

VT keywords name the tests. If a test gets a better name, change `plan.toml` with it and log that.

## Phases: how each goes wrong

### A · PHASE-01: the pure parts

Commits: the camera and the plan (EX-1 to EX-3); the settings (EX-8); the motion layer (EX-4 to EX-7, EX-9).

| risk | catch |
|---|---|
| the sign of the offset is wrong, or is used in two files | EX-3's test at a target camera that is not the origin; `grep` for camera arithmetic outside `camera.lisp` |
| `moved-plan` changes `show-camera` | no present expectation in `t/plan.lisp`, `t/camera.lisp` or `t/properties.lisp` is edited |
| a retarget forgets the offset last drawn | the retarget test starts in mid-slide, with the offset checked not to be 0 |
| the held window is taken from the old history, or an inactive tab counts | the two named tests, each with the two answers differing |
| the default is 180 already | EX-8: 0 until PHASE-05/EX-10. The design says 180; the plan's variance on C-115 says why |
| `t/animation.lisp` never runs | its suite's name in the gate's output |

`strip-after` has one test per row of design section 2's table. Put the table in the brief.

### A · PHASE-02: closed windows

Small. Each of the four tests is seen to fail before the filter (VA-1), so here the red is the control.
The trap: the checks that a drag is still live keep the whole plans (EX-2). Filtering those would end drags that go on today.

### B · PHASE-03: the ticker

Commits: `make-reporting-thread` with the saver and subscribers moved to it; `motion-instant` and `with-clock`;
`tear-down` out of `run`; then the ticker, its start and its failures.

| risk | catch |
|---|---|
| `tear-down` changes the order: gate, handoff, chrome, globals, disconnect, `*wm*` | read old and new side by side; the inner `unwind-protect` stays |
| the two thread bodies differ in what they catch, and the helper evens them out | only the binding of `*error-output*` is shared; the saver's `handler-case` and the subscriber's `unwind-protect` stay with them |
| a ticker left running after a failed `start`, or after the suite | EX-6's test joins the thread; count threads named for the ticker when the suite ends |
| a test that guesses a time | `waiting-thread` and joins; a lower bound only (STD-004) |
| the fixture for `start` leaves `*wm*` set, or rebinds a locked `sb-thread` function | EX-6 says how; `t/fixtures/globals.lisp` first |
| the closed gate expected to wake a parked ticker | it does not (EX-3); the teardown closes both |

The ticker tests run 20 times in a row, and once more while another process loads the machine.

**One Opus `capsule-worker`, read-only, reviews this diff fresh.** The reason: races are judged by reading, and the
sub-orchestrator wrote or steered the code. Ask it: which interleaving of `start`, `stop`, a failing ticker and river closing the connection
sends on a freed display, leaves a thread, or leaves the handoff open with no ticker? It replaces pi's
review for this phase; the oracle stays with pi.

### C · PHASE-04: render moves the strip

Commits, each green:

1. `cell-tiers` and `display-tiers` take the plan reader; `target-tiers`, `cell-offset`, `cell-frame-plan` (EX-1). No
   behaviour changes, since nothing has an offset yet.
2. `advance-strips` and `signal-motion`, with the ways to be at rest and the warnings (EX-2 to EX-4, EX-6 to EX-9).
3. Chrome and presses on a moving bar (EX-5): mostly tests.
4. The river test (EX-10).

A hand-back is allowed after any of them. Split the red of the second in three runs, all in `t/motion.lisp`: the slide and its
handoff (EX-2 to EX-4); at rest (EX-6, EX-9); the held window and warnings (EX-7, EX-8). One fixture first: a hand-built
WM with a strip, its duration and easing stated, a clock, and a step that renders at an instant.

| risk | catch |
|---|---|
| a test of a moving strip over a strip at rest | the fixture itself checks that the offset is not 0, so no test can forget |
| a layout reader gets the frame plan | pi `judgement` lists each caller of `cell-plan`, `cell-tiers` and `wm-tiers` with the plan it reads; compare with design section 3 |
| a render at rest writes to the handoff | writes counted at `handoff-put`, not inferred from the slot |
| the strips are advanced twice in a render, or read before they are advanced | one clock read counted per render |
| a press test at a point where the bars agree | EX-5: the point is chosen where the bar at rest and the bar of the frame before both have another tab |
| the pins case passes because both starting places agree | EX-7: the edit reorders the columns too |
| the river test drives its own slide | no `in-wm-settled` or `await-idle-after` after the focus change; it must fail with the ticker's requests off |
| the river test misses the frames between | record what was sent rather than poll for it |

Run the river test 20 times before the commit. If ticks do not bring frames, PHASE-05 does not start: escalate.

### D · PHASE-05 up to EX-9: drags

| risk | catch |
|---|---|
| the drag over before render sees it is tested through a drag render did see | VA-1: delete the write in `grab-site`, and the one-sequence tests fail |
| the refusal put in `drag-start-site` | the press must still focus the tile (EX-2) |
| a float drag stops the slide | EX-6, beside the same steps with a tile drag |
| `wm-tile-drag-since-render-p` cleared too early or too late | "the next focus scroll eases, also in the first sequence after a drop" beside "a release in the same sequence is at rest" |
| a seat removed in mid-swap | EX-5, with two seats |

EX-5 is a table: what ends the drag, whether render saw it, the outcome. Put it in the phase sheet and the brief.

### E · switch on, and PHASE-06

- **EX-10** in a commit of its own, after the checkpoint's repairs. Then the gate, and integration three times. A present
  test that breaks is news: find out why. Do not give it `:duration 0`.
- EX-2's three trials on a headless river, by script, results in the notes. Own runtime directory and display; never the
  user's session.
- The full `just perturb` is recorded for POL-002.
- **EX-4 and VH-1 are the user's**, after a promotion and a restart. The restart format does not change. Write the steps as a
  table, as SL-035 did. Leave PHASE-06 `in_progress` with VH-1 open.

## Checkpoint review, before EX-10

Scope: the source and tests of PHASE-01 to PHASE-05 as one diff, against design sections 2 to 6. Ask:

1. Give an order of events, within a sequence or across two, where a strip slides that should rest, rests that should slide, or
   never comes to rest. Two seats, pads and pins allowed.
2. Which reader of a plan takes the target where it needs the frame, or the reverse?
3. Which interleaving of the ticker, the WM thread and the teardown breaks a rule of section 6?
4. Which rule could be removed with every test still green?

Codex `gpt-6.2-sol` through `codex:ask`, with two pi `judgement` threads beside it (events and seats; tests). pi checks the repairs;
Codex gets one final verify. If Codex is unavailable, the pi threads and one Opus `capsule-worker` replace it: log that and go on.
A fresh sub-orchestrator runs the checkpoint and goes on to charter E.

## Negative controls

Break the rule, see the named test fail, restore, record it in the notes.

| phase | control |
|---|---|
| 01 | the offset's sign turned; floats moved too; `camera-then` without the plan's own camera; a retarget without the offset last drawn; the old history; an inactive tab held; an unchanged camera that drops the motion; a motion kept when every tile is replaced; `next-tick` counting from now each time |
| 02 | the filter out of `drag-start-site`; out of each of the two readers in the drop; the live checks filtered too |
| 03 | the handoff not closed after a failure; no last request; the last request unguarded; the ticker started after the WM thread; no `tear-down` in a failed `start`; the gate closed after the disconnect |
| 04 | `arrange` and the `tree` query given frame plans; a put on every render; a fullscreen float ignored, per tier; a closed handoff ignored; the record merged and not replaced; the warning on every render; the pinned float held; the ticker's requests off |
| 05 | the write in `grab-site` deleted; the slot cleared to nil and not to `tile-drag-running-p`; a float drag setting it; `moving-p` ignored, and applied to floats; the default back at 0 |

## Autonomy envelope (beyond `/super-orchestrator`'s defaults)

- **Decide, log, continue**: phase sheets; a VT's path or keywords; test names; fixtures; the split of a phase's commits.
- **Defer** (`doctrine backlog new`, or a log line): other things that could be animated; motion policy in the style (IMP-170);
  refresh rate (IMP-169); a swap press on a partly visible column at rest (ISS-046); the design's § Governance at reconcile.
- **Interrupt**: the river test shows that ticks do not bring frames; a moving strip, drag or thread outcome that the design does
  not give; a need to change `src/wm/cell.lisp`, the stored plan or the restart format; a second drawing path; any edit under
  `~/.config/orrery`; any promotion; weakening a control; a phase failing twice.

If a phase is parked: PHASE-02 and PHASE-03 do not need each other. PHASE-04 needs both, and all after it is a chain.

## Hand to `/audit` with

All phases `completed`, bar PHASE-06 for the user's VH-1; gate, integration and full perturb green on the final tree; the controls
run; the checkpoint ledger concluded; the autonomy log; what reconcile owes (PHASE-06/EX-5); VH-1's instructions.

## Rulings

- Agreed (user, 2026-12-16): `/super-orchestrator`, the main copy, the five charters, one Codex checkpoint before the
  slide is switched on, one Opus review of PHASE-03's threads.

## Run log

One line per phase: commit, gate, oracle, review, repairs, pi cost.

- PHASE-01: `004a46a0`, `e15a55ee`, `859a2ae6` · gate 19579, integration 1217 · oracle 3 gaps, closed · RV-225, 4 of 9 fixed · 26 controls caught · pi $0.35
- PHASE-02: `a5e62846` · gate 19608, integration 1217 · oracle 1 gap, closed · RV-226, 3 of 6 fixed · 10 controls caught, one after a new test row · pi $0.22
- PHASE-03: `721ab69a`, `fba62216`, `0e8589e1`, `a6b99f6c`, `3f92d508` · gate 19688, integration 1217 · oracle 4 gaps, closed · RV-227, 6 of 12 fixed, ISS-049 deferred · 27 controls caught, two after the harness was mended · pi $0.28, one Opus review
- PHASE-04: `e18ec4da`, `67094dbc`, `e3f4b4b9`, `3f650a61`, `b1917caa`, `ce1ac907` · gate 20062, integration 1223 · oracle 5 gaps, closed · RV-228, 7 of 12 fixed · 25 controls and the river one caught, two after new checks · pi $0.66
- PHASE-05 to EX-9: `666e03a6` · gate 20419, integration 1223 · oracle 2 gaps, closed · RV-229, 5 of 9 fixed · 26 controls caught, one after a new check · pi $0.50
- Checkpoint: RV-230, Codex and two pi threads · 2 of 15 fixed (`c6709839`), ISS-050 deferred, 5 refuted · all verified by Codex on the repaired tree · 2 controls caught · pi $0.55
- PHASE-05/EX-10: `e11cffd6` · gate 20452, integration 1223 three times · 3 controls caught · no pi
- PHASE-06: `229020cd`, `2bcc3318`, `be45490b` · gate 20452, integration 1223, perturb `all: pass` · four river trials as the design says · EX-4 and VH-1 open, the user's · no pi
