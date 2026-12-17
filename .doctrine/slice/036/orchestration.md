# SL-036 orchestration sketch

A working note for the seat that drives this slice to audit. **Not a contract.**
`design.md` and `plan.toml` outrank it. Change it as the run teaches you something.
Durable lessons go to `notes.md`, not here.

Written 2026-12-17 at `06c74a2e`: design locked (revision 86), plan reviewed (RV-223, RV-224), slice `ready`,
0/11 phases. Agreed by the user the same day; see Rulings.

| | |
|---|---|
| plan | `plan.toml` (11 phases) · `plan.md` (read § Sequencing, § The upgrade and § Notes before any charter) |
| design | `design.md` (locked; the authority for every criterion) |
| binding rows | `commitment-ledger.toml` (309 rows; `satisfied_by` names the phase) |
| run log | `notes.md` (`## Implementation run`, `## Review passes` and `## Autonomy log` go there) |
| precedent | `../037/orchestration.md`, and `../037/notes.md` § Review passes: same shape, same machinery |

## What is hard about this slice

1. **The cutover** (PHASE-08). A script that stops processes, moves a checkout and rewrites the file that holds the
   user's arrangement. It is rehearsed on the machine where the user's own orrery is running.
2. **Nothing open** (PHASE-02, PHASE-06, PHASE-07). A container's active child can be NIL for the first time. Every reader
   has to accept that, and one that does not fails only in a tree where everything is minimised.
3. **`master-stack`** (PHASE-04). Two ways to read its columns, and an order of children that three edits rebuild today.
   A wrong reader is right whenever no bar stands before the master.
4. **Two histories** (PHASE-05, PHASE-07). Stacking keeps suppressed windows; everything else drops them. The wrong one
   shows only with overlapping floats, one of them shaded.
5. **The order of events in a gesture** (PHASE-10). A close and a release in one drain; a press during a slide; a release
   long after its press.

Two reviews of the plan have closed most gaps in sequencing. So the effort goes to negative controls, to trees with nothing
open, and to the cutover.

## Shape: super-orchestrator, nine charters, mostly pi

```
seat (Opus, /super-orchestrator)     hand-backs, escalations, morning report
  └── sub-orchestrator (Opus)        1-2 phases; sheets, gates, commits, doctrine
        ├── pi `implement`           red tests, green code, repairs
        ├── pi `judgement`           per-criterion oracle; review of the diff
        ├── Opus capsule-worker      review of PHASE-08's script; a diagnosis two attempts missed
        └── Sonnet capsule-worker    only after pi fails twice
  Codex gpt-6.2-sol                  two checkpoint reviews
```

| charter | work | rows | weight | why grouped |
|---|---|---|---|---|
| A | PHASE-01 | 24 | small | pure; warms up the machinery |
| B | PHASE-02 | 43 | heavy | every later phase stands on it; may hand back at a seam |
| C | PHASE-03, PHASE-04 | 13 + 36 | small + heavy | one subject: edits beside a bar. PHASE-04 reuses PHASE-03's handlers |
| D | PHASE-05, PHASE-06 | 13 + 16 | medium each | shaded floats, then how bars are drawn |
| E | PHASE-07 | 32 | heavy, subtle | the keyboard, for every seat |
| F | PHASE-08 | 29 | heavy, risky | alone, so that the cutover has room |
| — | **checkpoint 1** (Codex) | | | the last point before anything can set the mark |
| G | repairs, PHASE-09 | 52 | heavy | commands and the client's request |
| H | PHASE-10 | 51 | heavy, subtle | gestures |
| — | **checkpoint 2** (Codex) | | | the order of events in PHASE-09 and PHASE-10 |
| I | repairs, PHASE-11 up to the user's steps | 14 | small | documents and closing runs |

(Rows are ledger rows that name the phase; some name two.) Serial throughout. `plan.md` lets PHASE-03 and PHASE-04 run in a
second workspace beside PHASE-05 to PHASE-08. Not worth it: host gates then compete, and both lines edit `plan.lisp`.

**Why two checkpoints**, when SL-035 and SL-037 had one: a third of the rows come after the first. SL-037's checkpoint found its
only real faults in event order and arithmetic, and PHASE-10 is mostly event order.

**How long**: four and a half to six hours, unattended. SL-035 did 279 rows in about 3.4 hours and SL-037 186 in about 2.7, without
the hours one hung control cost it: 70 to 80 rows an hour. The rest is the rehearsals and the second checkpoint.

## Where: the main copy

`/home/david/dev/orrery`, jj workspace `default`, on the line ahead of `main`.

- **SL-037's audit repair has landed** (`e6601597`, comments only). Before that, on 2026-12-17, the session `moha` was auditing SL-037 (RV-231) and held uncommitted
  comment changes in `src/model/handoff.lisp` and `src/packages.lisp`. PHASE-01 edits `packages.lisp` (its EN-2). Start when
  `jj diff --stat` shows no source file. SL-037's reconcile and close edit specs and records, so they can run beside this.
- **PHASE-02/EN-2 is met**: SL-037's final source `be45490b` is on `main`. Charter B still reads the four functions EN-2 names again.
- **Before each phase**, `jj diff --stat` (the plan's last EN). Others' uncommitted `.doctrine` files are normal. If another
  session has changed a source file the phase edits, stop and escalate. Do not move to a workspace unasked.
- **SL-037's reconcile may edit specs this slice reads.** The design is the authority here; a conflict goes to `/consult`.

### Promotion, and the user's live session

Promotion is the user's. The run never promotes, never restarts the user's orrery and never edits `~/.config/orrery`.

| the line holds | a promotion and restart |
|---|---|
| up to PHASE-07 | safe: nothing sets the mark, and the format is 6 |
| PHASE-08 or later | **loses the arrangement**, by a crash too, unless the chore's script is already running |
| PHASE-09 without PHASE-10 | as above; also, a click on a minimised bar does nothing, and `restore-last` brings the window back |

**Two pushes to the user** (`PushNotification`, one line each):

1. When charter E ends: the last commit that can be promoted without the upgrade. Name it.
2. When PHASE-08 is committed: EX-8's warning, with the chore's id. The hand-back to the user repeats it in full.

## Machinery

- **Host gate** (authoritative): `nix develop -c just gate`. Last recorded on `be45490b`: 20452 checks (one or two more or fewer from
  run to run), 0 lint warnings. `nix develop -c just integration`: 187 tests, 1223 checks, 11 s. Both cheap, so run both at the end
  of every phase. The seat records a fresh baseline at preflight.
- Send output to a file and read the exit code, not a pipe. A green unit run prints a compile error on purpose.
- **Never run a host gate while pi compiles or edits.** Two compiles at once break each other.
- `just perturb` once, in PHASE-11, when the machine is quiet, with a short `TMPDIR`: under one of 60 characters four workers hung.
  Under load a timing test can miss (`mem.fact.orrery.perturb-16way-timing-flake`): rerun the failing row alone before believing it.
- After an edit to `src/packages.lisp` the first `just lint` can show 2 warnings and the next 0 (ISS-040). Only a repeat counts.
- **Scripts**: copy `gate.sh`, `waitrun.sh`, `controls.py`, `rv.py` and `p1-common.md` from `.doctrine/state/slice/037/` to
  `.doctrine/state/slice/036/`. Change the slice's number in each; `commit.sh` has an old session's trailer, so write the
  current one. `gate.sh LOG [RECIPE]` runs a host recipe and prints counts and failures. `controls.py COPYDIR pN [NN...]` runs the
  table in `pN_controls.py` in a copy of the tree, bounded at 300 s a control. `TIMED OUT` and `NO RESULT` do not count as caught.
- **Bound every wait.** One hung control cost SL-037's charter B several hours.
- **Controls** run in a copy, never in the working tree. A copy needs `CL_SOURCE_REGISTRY` set inside it, or the repo's code loads
  instead (memory `mem_01a24b03774773c19f94130edb8df014`).
- A `let` of a special that has no `defvar` yet binds it lexically (memory `mem_01a244663f2670819a8f94f25d8801c3`): land slots and
  stubs with the red tests.
- **pi**: the seat probes both forms at preflight and records the result in `notes.md`. SL-037 found: `implement` runs `just test` and
  `just lint`, with the first lint of each run always failing on an empty cache (only the second counts); `judgement` is
  read-only; neither has nix. Caps: 60 requests, 280k context, 900 s, $1.
- **Every `implement` brief** names the recipes it may run; forbids `integration`, `perturb`, `style-independence` and all VCS
  commands; asks for an answer by request 35; gives line ranges. Three runs of SL-037 stopped at their request limit.
- **Files over 2000 lines** here: `t/chrome.lisp`, `t/plan.lisp`, `t/properties.lisp`, `t/commands.lisp`, `t/restore.lisp`,
  `t/context.lisp`, `t/tree.lisp`, `t/pads.lisp`, `t/seat.lisp`. Over 1000 in `src`: `model/plan.lisp`, `model/chrome.lisp`,
  `model/tree.lisp`, `model/restart-state.lisp`, `commands/commands.lisp`.
- **`judgement` briefs** give exact ranges and "answer by request 22".
- pi sees only the repo, and no pictures. Hand it diffs and specs under `.doctrine/state/slice/036/`.
- **pi's habits**: right first time on green, and on red when the sub-orchestrator has put the stubs and exports in place; tests twice
  as long as needed, to be folded by hand. Where the green is smaller than its brief, the sub-orchestrator writes it.
- **Learnt in PHASE-01**: check every expected value of a red test by hand before the green (two of pi's were wrong, and red hides that). A `judgement` run can run `just test`
  too: forbid it in the brief, as host gates and controls compete. Do not edit `src` while `controls.py` runs: it reads the working tree. A wait in the foreground goes
  to the background after 180 s, so start `waitrun.sh` there at once. A red brief with tests for three files runs out of requests: split it. Trees in tests: `(:minimised ITEM-FORM)`.
- **All test files share one package**, which also uses `orrery.commands`. A helper named like one in another file, or like a new
  command (`minimise`, `restore-last`, `detach-minimised`), breaks tests elsewhere. `rg` the name first, and tell pi to.
- **`pi_agent_wait`**: always name your run ids, or it answers other sessions' runs.
- **Codex** through `codex:ask`: list the models first. On 2026-12-17 `gpt-6.2-sol` is current for its tier. It can exit in mid-turn with
  nothing on the ledger: resume its thread, and brief it to record findings as it goes.
- **Background tasks** are enabled: a spawn wakes its parent when it ends. Spawn depth is unset.
- **VCS**: jj. `jj st`, then `jj commit -m … <paths>`, source first and `.doctrine` separately. Never bare `jj commit`,
  `git stash` or `git checkout`. This replaces the skills' `git commit`.
- **`record-delta`**: name the range; a completed phase otherwise records others' commits too.
- **New ids**: let the CLI allocate; other sessions create records too.
- **The spike** (`.doctrine/state/slice/036/spike/`) shows that the turned bar reads well. It is not a draft of the code; briefs say so.

### Anything that runs a river

- Always in a runtime directory of its own, with `WAYLAND_DISPLAY` and `DISPLAY` unset, and a short path. `trials.sh` in
  `.doctrine/state/slice/037/` is the pattern.
- Headless, with `grim` for pictures. Not `just nested`, which opens a window on the user's desktop.
- Stop only processes you started, by the pid you recorded. Never `pkill`, and never find orrery or its loop by name: the user's own
  session would match.

## Per-phase loop (inside a charter)

1. **Phase sheet** via `/phase-plan`: tasks, design sections by heading, the quotes of the phase's ledger rows. Use the seams
   `plan.md` § Notes gives for PHASE-02, 07, 08 and 10 as commits of their own.
2. Flip `in_progress`.
3. **Red**: the sub-orchestrator lands the bare slots, stubs and exports; pi writes the tests, each failing for its own reason.
4. **Green**: pi, from pasted design text and named functions, or the sub-orchestrator where that is shorter.
5. **Gate** and integration on the host.
6. **Controls** (below).
7. **Oracle**: one pi `judgement` run over every EX, VT and VA: which test fails for each clause? Then
   `doctrine slice verify-vt 36`.
8. **Review**: one pi `judgement` run on the diff: name the mutation the tests would miss, any reader that breaks with nothing
   open, and any copy of an existing helper. Findings go on a new RV ledger; the sub-orchestrator judges them.
9. Repair, gate, commit, flip `completed`, `record-delta`, notes, autonomy log.

VT keywords name the tests. If a test gets a better name, change `plan.toml` with it and log that.

## Phases: how each goes wrong

### A · PHASE-01: the mark

| risk | catch |
|---|---|
| `reitem` keeps zooms on a container too | the test gives the container child both marks and expects one |
| the mark of a minimised container is lost, or doubled, as it collapses into its last child | a last child with a zoom mark of its own keeps it and gains `:minimised` |
| the drop on a move to another context put in `fresh-child` | a move within the context keeps the mark, beside one that does not |
| only the moved container's own mark is dropped | EX-4's "everything inside": mark a window two levels down |
| `tree-set-marks` still normalises | a one-child container elsewhere in the tree, for a zoom mark as well |

### B · PHASE-02: rules give a bar

Commits, as `plan.md` says: the split; the evaluator and its NIL readers; then each rule. A hand-back is allowed after any.

| risk | catch |
|---|---|
| a reader of the active child breaks on NIL | before the code: a census of every caller of `container-entry-active`, `active-child`, `active-leaf` and `active-occurrence`, in the sheet. Then EX-8's one tree, put through evaluate, chrome, hit test, neighbour search and literal |
| the bar is as thick as its tile, not as `:bar-height` | a style with a gap, reserved rings and shared borders, each not 0 |
| a rule reads the style | `rg` for style readers in `builtin-rules.lisp` |
| the cap tested only where it does not bind | more bars than fit, with an open child that must keep some space |
| `master-stack` changes early | its path through `share` is its own until PHASE-04 (EX-5). Name the interim test in the sheet; charter C deletes it |
| an expectation that stood is edited | read the diff of `t/` for removed lines: there should be none (EX-10) |
| `run-extent` given the container's own params | the camera test reaches the last bar only with `rule-call-params` |

### C · PHASE-03, then PHASE-04

PHASE-03 is small. Its trap is EX-5: the test compares the pointer's pixels with the boundary's, and never with a fraction the
code computed.

PHASE-04: commits for the two readers and the layout (EX-1 to EX-3), the order (EX-4, EX-6), then arrivals and departures (EX-5, EX-7,
EX-8). Put design section 3's pictures, the `column-top` table and the table of the group left behind in the briefs as they are.

| risk | catch |
|---|---|
| a handler reads the dealt columns where it needs those laid out, or the reverse | a list of readers against design section 3; tests with a left column that is dealt and not laid out |
| every test has the master first, so a wrong order passes | each edit's test has a bar before the master; the property draws 0, 1 and 2 |
| `(cons master …)` survives | `rg 'cons master' src`: today `builtin-rules.lisp:88`, `direction.lisp:96` and `:194`, `resize.lisp:95` |
| a mirror or a resize promotes another window | EX-4's rows, one by one |
| the last open window leaves the master's group | four cases: the group collapses or stays, sent left or right |
| the interim test and path of PHASE-02 stay | EX-3; `rg` for both |

### D · PHASE-05, then PHASE-06

PHASE-05 is a change of signatures. EX-2 changes every caller in one commit: today `src/wm/{cell,wm,context,drag}.lisp`,
`src/model/drag.lisp`, and in `t` `cell`, `commands`, `tiers`, `selection`, `events`, `chrome-applier`, `plan`, `drag-session` and
`fixtures/wm.lisp`. `plan-inputs` goes through `multiple-value-call`, so a fifth value shifts arguments silently.
The sub-orchestrator does this commit; a brief would be longer than the work.

| risk | catch |
|---|---|
| the new argument is optional, and a caller is missed | it is required (EX-2) |
| a copy of a plan drops `stacking` | `moved-plan` and `layer-plan` each tested with it set |
| a shaded bar is drawn but cannot be hit, or is hit over its whole box | EX-4's two points: on the bar, and in the box below it |
| the title's place is guessed | compare the shaded bar with the title of the same float open, titles on and off |
| PHASE-06: the turn goes the wrong way, and a test of sizes passes | EX-3 reads pixels, with a picture that is not symmetric |
| the borders are asked for before the sides are turned | one test for each side that is shared |
| a bar turns without changing size, and is not painted again | a square bar |

### E · PHASE-07: the keyboard

EX-1 to EX-4 first, green by themselves, then navigation and arrivals. The census of VA-1 comes before the code: every reader of
`seat-stored-history`, `seat-history` and `owned-windows`, marked filtered, compares or saves, or passes on.

| risk | catch |
|---|---|
| one seat tested | each row of EX-2 and EX-4 with two seats |
| the filter in `owned-windows` | the cell still draws the bar and takes its press |
| stacking read after the filter | VT-8, through `arrange`: three overlapping floats, the middle one shaded, with a preview running |
| a refusal in `take-focus` alone, after `user-focus` has ended the switch | a pending switch is still pending after the refusal |
| a pad keeps the keyboard by a suppressed window | the window pinned later does not take it |
| the property never reaches a hard case | count how many of its trees have a minimised container, a pad and a switch |

**The look, VA-1**: a headless river, marks written by the sub-orchestrator, `grim`, and the picture read by it. Keep the pictures in
`.doctrine/state/slice/036/` for the user's live check.

### F · PHASE-08: saved, sent, published

Commits: events and queries (EX-5, EX-6); the format (EX-1, EX-2); the first proposal (EX-3, EX-4); the cutover script and its
chore (EX-7). Run integration for the third.

| risk | catch |
|---|---|
| EX-4's river test passes without the code | it is seen to fail first (ISS-048) |
| a matched window's silence tested where nothing is sent to anyone | another window in the same hidden pad is sent 0 × 0 in that `arrange` |
| an arriving or leaving window gives a minimise or restore event | EX-5's last rows, each tested |
| format 7 without the script, at a hand-back | they land in one charter. If it must stop between them, it says so and the seat pushes the warning at once |

**The cutover.** Start from CHR-042's script, `.doctrine/state/slice/035/chr-042/to-format-6.lisp`. It has run on a synthetic file only.
Create the chore for this slice first, so that the steps have a home.

- **Rehearse in a clone** (`git clone`, never `cp -a`: `notes.md`, § Implementation run), never here. `scripts/promote` moves `main`, `stable` and `.worktrees/stable` of the repo it runs in. A clone in a
  scratch directory has its own. Check afterwards that the real bookmarks and the real stable checkout have not moved.
- **The loop and the process are named by pid**, given to the script. It refuses a pid that is not the parent it expects.
- **It always resumes the loop**, on every way out, an interrupt of its own included. River without a window manager takes no key.
- The four runs VA-1 asks for, each with its output in the notes: success; the decoder refuses; a window arrives in a
  hidden pad after the check; the old process is killed before the check.

| outcome to prove | by |
|---|---|
| the file is changed only when it is safe | the bytes of the file before and after each failed run |
| the old build comes back on its own arrangement | the windows' places read from the old build after it restarts |
| the successor really waited | the loop's shell seen stopped, and the new process's start time after the conversion |

**One Opus `capsule-worker`, read-only, reviews the script and its steps fresh.** The reason: it acts on the user's live session, once,
with no second try if it loses the file. Ask it: from which step can a crash, a signal, a wrong pid or a full disk leave the loop stopped,
the file half written, or the new build reading format 6?

### G · PHASE-09: commands and the client's request

Commits: `restore-item` and the three routes of `focus-window` (EX-1, EX-2); the commands (EX-3 to EX-6, EX-10); the request (EX-7 to EX-9).

| risk | catch |
|---|---|
| a route focuses first and restores later | each of the three routes tested with a minimised window inside a minimised container |
| a refused focus opens the window | the hidden pad's window keeps its mark |
| `restore-last` chooses the same window each time | press it until nothing is left, with a shown pad that holds one of them |
| `detach-minimised` refuses the whole list for one closed window | EX-5's case |
| the early request marks after the first proposal | the operations sent in that sequence, in order, with and without a claim |
| a claimed window gets a history entry | EX-8 |
| a key is bound in `src` | PRD-003. The morning report offers the bindings for the user's config; it does not write them |

### H · PHASE-10: gestures

Commits: the pure value; tiles and containers; floats. Read again first what EN-3 names. Put design section 6's two tables in the brief.

| risk | catch |
|---|---|
| a table test that repeats the code's own conditions | the expected outcomes are copied from the design's table, with times on both sides of 220 ms and distances on both sides of 8 pixels |
| the clock read in the manage sequence | two presses handled by one slow sequence keep their interval (EX-10) |
| the release trusts the press | closed, opened or minimised during the hold, and the close in the same drain |
| the interval after a restore starts at the press of a float held for long | EX-3 |
| the threshold applied to drags with a modifier | they move from the first pixel (EX-7) |
| a press on a container's bar sends the keyboard to a pad | EX-5, with a pad that shows one of its windows open |
| a press in a slide tested at rest | `t/motion.lisp`'s `with-slide` checks that the offset is not 0; choose a point where the bars at rest and as drawn differ |
| SL-037's tests edited to pass | EX-13: none is |

Run the river test of EX-11 20 times before the commit.

### I · PHASE-11: up to the user's steps

- EX-1's documents; the samples in `docs/control-socket.md` are the output of a run, not typed.
- EX-3's table of key tests, and EX-6's reconcile list, each compared with the design item by item.
- The full `just perturb` is recorded for POL-002.
- The cutover is rehearsed again with the final code (EN-2).
- **EX-4, EX-5, VH-1 and VH-2 are the user's.** Write both as tables of steps, as SL-037 did for its VH-1: what to do, what it should do, what was seen.
  Leave PHASE-11 `in_progress` with them open.

## Checkpoint reviews

Both: Codex `gpt-6.2-sol`, beside two pi `judgement` threads with different briefs. pi checks the repairs; Codex gets one final verify.
If Codex is unavailable, the pi threads and one Opus `capsule-worker` replace it: log that and go on. A fresh sub-orchestrator runs each
checkpoint and goes on to the next charter.

**1, before PHASE-09.** The source and tests of PHASE-01 to PHASE-08 as one diff, without the script. About 200 rows, so split the files by
question and give ranges. pi threads: layout and edits; seats and tiers.

1. Give a tree, marks and a history where an edit loses a window, changes the order or the master, or where some reader breaks because nothing is
   open.
2. Which reader of a history takes the filtered one where it needs `stacking`, or the reverse?
3. Give two seats, a pad and the pins a state where the keyboard is on a suppressed window, or on nothing while an open one is there to take it.
4. Which rule could be removed with every test still green?

**2, after PHASE-10.** The diff of PHASE-09 and PHASE-10 against design sections 5 to 7. pi threads: events; tests.

1. Give an order of events, in one drain or across several, where a press or a release restores, minimises, moves or focuses something the
   design does not say. Two seats, a slide, a lock, a closing window and a pending switch allowed.
2. By which path does a window get the focus before it is restored, or lose its mark through a refusal?
3. When is a client's request applied to the wrong occurrence, or twice?
4. Which rule could be removed with every test still green?

## Negative controls

Break the rule, see the named test fail, restore, record it in the notes.

| phase | control |
|---|---|
| 01 | `reitem` drops the mark; the mark not passed on at a collapse; the drop put in `fresh-child`; the drop for the container alone; `tree-set-marks` normalises; `suppressed-windows` without ancestors |
| 02 | no cap; the room left out of the extent; a rule that always shares by all the children; the fold skipped for a child the rule hid; `run-extent` by the container's own params; `recent-child` without its second fallback; a hidden tab not proposed a size |
| 03 | a minimised container entered; the next sibling taken instead of the nearest open one; bars subtracted at a `run-h` edge; a drop allowed on a bar |
| 04 | placements master first; the dealt columns read by the step, and by the edge handler; `with-master` at the front; the leaving child not told; the right-hand position without *m* |
| 05 | `stacking` filtered; `stacking` out of `plan-current-p`; the shaded bar not raised; the whole box hit; a shadow cast |
| 06 | +90 degrees; the sides not mapped; orientation out of `same-chrome-content-p`; the caption without its last fallback; the fallback colours swapped |
| 07 | each of the five readers unfiltered; the filter in `owned-windows`; the refusal after the switch ends; the cell not forgotten; the primary seat only; `stacking` taken after the filter; folded accordion strips left out too |
| 08 | `proposed-p` never set; not set for a matched window; the mark out of the saver's comparison; events for an arriving window; events for a container alone |
| 09 | `restore-item` without ancestors; focus before restore; the refusal after the restore; `restore-last` through `focus-window`; a closed window in the list; the flag not cleared; `:minimize` tied to `*client-maximize*` |
| 10 | interval and threshold off by one on each side; the clock read in the sequence; the interval from the press; the threshold not sticky; the release without its check; a container's press that falls back to the region's window; the threshold on a modifier drag |

## Autonomy envelope (beyond `/super-orchestrator`'s defaults)

- **Decide, log, continue**: phase sheets; a VT's path or keywords; test names; fixtures; the split of a phase's commits.
- **Defer** (`doctrine backlog new`, or a log line): the glyph and buttons on bars (IMP-118); restoring movement mode (IMP-166); float titles by
  default (IMP-171); pickers; several outputs; an older fault that a checkpoint finds.
- **Interrupt**: a layout, focus or gesture outcome the design does not give; a change to a saved shape, beyond the number; migration code
  in `src`; a second stored piece of layout state; any key bound in `src`; any edit under `~/.config/orrery`; any promotion; anything that
  touches the user's session, its state file or the real `stable`; weakening a control; a phase failing twice.

If a phase is parked: PHASE-03 and PHASE-04 do not hold up PHASE-05 to PHASE-08, nor the reverse. PHASE-09 needs both lines, and all after it is a
chain.

## Hand to `/audit` with

All phases `completed`, bar PHASE-11 for the user's VH-1 and VH-2; gate, integration and full perturb green on the final tree; the controls
run; both checkpoint ledgers concluded; the cutover rehearsed on the final code; the autonomy log; what reconcile owes (PHASE-11/EX-6); the steps
of the upgrade and of the live check.

## Rulings

- Agreed (user, 2026-12-17): `/super-orchestrator`, the main copy, the nine charters, both Codex checkpoints, one Opus review of the
  cutover script, and a run that goes on past PHASE-08 without waiting for the user.

## Run log

One line per phase: commit, gate, oracle, review, repairs, pi cost.

- PHASE-01: `df27c030` · gate 20632, integration 1223 · oracle 3 gaps, closed · RV-232, 7 of 9 fixed · 21 controls caught · pi $0.39
- PHASE-02: `e1a582e8`, `c1d30c5c` · gate 20998, integration 1223 · oracle 5 gaps, closed · RV-233, 6 of 9 fixed · 28 controls caught · pi $0.58
- PHASE-03: `2de94293` · gate 21125, integration 1223 · oracle 3 gaps, closed · RV-234, 5 of 6 fixed · 19 controls caught · pi $0.52
- PHASE-04: `4fb0cfa4`, `ddc8ed89` · gate 21309, integration 1223 · oracle 4 gaps, 1 real, closed · RV-235, 4 of 7 fixed · 30 of 31 controls caught, 1 equivalent · pi $0.94
- PHASE-05: `d6abce01`, `1d158e83` · gate 21398, integration 1223 · oracle 5 gaps, closed but one equivalent · RV-236, 6 of 8 fixed · 21 controls caught · pi $0.29
- PHASE-06: `97bc0f18` · gate 21493, integration 1223 · oracle 2 gaps, one a fault, closed · RV-237, 4 of 7 fixed · 28 controls caught · pi $0.17
- PHASE-07: `4fe3a8ef`, `678bec31` · gate 21722, integration 1223 · oracle 5 gaps, 4 closed · RV-238, 4 of 9 fixed · 36 of 38 controls caught, 2 equivalent · pi $0.11
- PHASE-08: `eae77224`, `4f0905d0` (CHR-045), `5acf25f8` · gate 21797, integration 1230 · oracle 7 gaps, 4 closed · RV-239, 10 of 12 fixed, one Opus review of the script · 26 controls caught · 9 runs of the cutover · pi $0.17
- checkpoint 1: `8b317008` · gate 21810, integration 1230 · RV-240, 10 findings, 7 repaired, 1 deferred · 7 controls caught · Codex, three turns · pi $0.41
- PHASE-09: `cf942b63`, `23e80f06`, `8cb9ed61`, `cc7adb6a` · gate 22063, integration 1230 · oracle 12 gaps, 5 closed · RV-241, 3 of 7 repaired · 41 controls caught · pi $0.25
- PHASE-10: `60cb47e2`, `00b2d751`, `5600db59`, `ed1b11b9` · gate 22405, integration 1240 · oracle 10 gaps, 3 closed · RV-242, 3 of 8 repaired · 48 controls caught · the river test 40 times · pi $0.32
- checkpoint 2: `49cba5e7`, `397bbec2`, `72bb9c65` · gate 22502 · RV-243, 12 findings, 10 repaired, 1 deferred · 31 controls caught · Codex, four turns · pi $0.40
- PHASE-11: `f7781c1e`, `16d74e8d`, `e742e0ac`, `595f2c20` · gate 22523 checks, 0 failed, lint 0 · perturb pass · the cutover rehearsed again, 4.3 s without keys from cold · pi $0.07 · open: VH-1, VH-2
