# SL-041 orchestration sketch

A working note for the seat that drives this slice to audit. **Not a contract.**
`design.md` and `plan.toml` outrank it. Change it as the run teaches you something.
Durable lessons go to `notes.md`, not here.

Written 2026-12-18 at `08f76abf`: design locked (run revision 77, RV-248), plan reviewed (RV-251 commitments,
RV-252 sequencing, both concluded), slice `ready`, 0/6 phases.

| | |
|---|---|
| plan | `plan.toml` (6 phases) · `plan.md` (read § Sequencing and § Notes before any charter) |
| design | `design.md` (locked; the authority for every criterion) |
| binding rows | `commitment-ledger.toml` (222 rows, 3 realisation variances; `satisfied_by` names the phase) |
| run log | `notes.md` (`## Implementation run`, `## Autonomy log` go there) |
| precedent | `../036/orchestration.md` (machinery, scripts, controls) · `../013/orchestration.md` § Where this runs (a jj workspace) |

## What is hard about this slice

1. **Two pools, one step** (PHASE-01, PHASE-02). Super+arrow must not change by a pixel while its choosing moves into
   `step-towards`. A reach pool that is right on the design's example can still be wrong on the strip-first rule, the
   owned filter and the layer filter, each of which a happy-path fixture never meets.
2. **A plan's inputs** (PHASE-03). `plan-inputs` goes through `multiple-value-call`: a sixth value shifts arguments
   silently if a caller is missed. 43 test call sites. PREVIEW is a third optional argument (RV-252 F-1).
3. **Who reads which history** (PHASE-04, PHASE-05). `pending-candidate` must never reach `seat-history` (it recurses);
   the plan's history keeps a previewed minimised window while `seat-focus-history` drops it; `active-cell` must not
   follow a suppressed candidate. Each wrong choice passes every test that has no minimised candidate.
4. **Shown focus versus keyboard focus** (PHASE-04). For the first time they part. A reader that paints from the
   keyboard looks right in every test where the candidate is open.
5. **Derivation, not storage** (PHASE-05). A step holds only its subject and cell; window, origin and resolution are
   derived on each read. Caching any of them passes the happy path and breaks the mid-gesture table.
6. **Event order under river** (PHASE-06). The release, the focus and the restore in one drain.

## Shape: super-orchestrator, five charters and one checkpoint, mostly pi

```
seat (Opus, /super-orchestrator)        hand-backs, rebases, escalations, morning report
  └── sub-orchestrator (Opus)           1-2 phases; sheets, gates, commits, doctrine
        ├── pi `implement`              red tests, green code, repairs
        ├── pi `judgement`              per-criterion oracle; review of the diff
        ├── Sonnet capsule-worker       PHASE-04's property oracle rewrite; after pi fails twice
        └── Opus capsule-worker         checkpoint review; a diagnosis two attempts missed
```

| charter | work | rows | weight | why grouped |
|---|---|---|---|---|
| A | PHASE-01, PHASE-02 | 24 + 49 | medium + medium | pure, one file pair (`neighbour.lisp`, `chrome.lisp`); PHASE-02 stands on PHASE-01's stops |
| B | PHASE-03 | 22 | medium, mechanical | a signature change across src and t; the sub-orchestrator does the call-site commit itself |
| C | PHASE-04 | 60 | heavy | switcher, preview, shown focus, the property oracle; alone |
| D | PHASE-05 | 64 | heavy, subtle | the step and the mid-gesture table; alone |
| — | **checkpoint** | | | PHASE-03 to PHASE-05 as one diff: the gesture seam, before a key can start it |
| E | repairs, PHASE-06 | 49 | medium | thin commands, the camera tests, the river test, perturb |

Serial throughout. `plan.md` allows PHASE-02 beside PHASE-03 to PHASE-05; not worth it in one workspace.

**Codex**: none by default (the user excluded it from the plan run). The checkpoint is two pi `judgement` threads with
different briefs plus one Opus `capsule-worker`. If the user opts in, Codex `gpt-6.2-sol` takes the final verify instead
(list models first; it can exit mid-turn: resume, and brief it to record on the ledger as it goes).

**How long**: 222 rows at SL-036's 70 to 80 rows an hour, plus the checkpoint: three to four hours unattended.

## Where: a jj workspace of its own

`/home/david/dev/orrery/.worktrees/sl-041`, workspace name `sl-041`. Other sessions keep the default workspace
(SL-040 and SL-042 are in design there). `.worktrees/` is ignored by the repo and by ASDF (CHR-002).

**Create it (seat, preflight, human present):**

1. `jj workspace add .worktrees/sl-041 --name sl-041 -r 08f76abf` (SL-041's "status ready" commit, or a later SL-041
   doctrine commit such as this file's).
2. `direnv allow .worktrees/sl-041`, then `direnv exec .worktrees/sl-041 env | grep CL_SOURCE_REGISTRY`: it must name
   the workspace, or the repo root's code loads instead.
3. **Doctrine state is per checkout** (`.doctrine/state/` is gitignored). In the workspace: `doctrine slice phases 41`
   once, and every doctrine verb (phase status, `verify-vt`, `record-delta`) from the workspace root. The default
   workspace's SL-041 sheets go stale; nothing reads them. Review ledgers (`doctrine review …`) are tracked files: raise
   and dispose them in the workspace, committed on its line.
4. Copy SL-036's helpers (`gate.sh`, `waitrun.sh`, `controls.py`, `rv.py`, `commit.sh`) from the **default** checkout's
   `.doctrine/state/slice/036/` to the workspace's `.doctrine/state/slice/041/`. Change the slice number; write this
   session's trailer into `commit.sh`.
5. **pi in the workspace**: give runs `cwd = /home/david/dev/orrery/.worktrees/sl-041`. The policy roots include
   `/home/david/dev/orrery`; preflight proves a write-form run there edits workspace files and runs `just test` green.
6. Host gate from the workspace: `cd .worktrees/sl-041 && nix develop -c just gate` (memory: fresh `nix develop`, not
   the inherited direnv env). Record the baseline in `notes.md` § Implementation run.

**Commits** go on the workspace's line: `jj commit <paths> -m …` from the workspace root, source first, `.doctrine`
separately. Never bare `jj commit`, `git stash` or `git checkout`. The workspace has no other writers, so `jj st` there
shows only the phase's files; anything else is an interrupt. `record-delta` names its range.

**Rebasing onto the default line.** Other sessions commit doctrine records (and perhaps code) on the default line.

- When: at preflight, before charter C, and before charter E. The seat does it, only between charters.
- How: `jj rebase -b @ -d main` from the workspace. First check with `jj log` that no commit being moved carries
  `main` or `stable`: jj moves bookmarks with a rebased commit (memory: rebase carries bookmarks). Then the host gate in
  the workspace.
- Conflicts: `.doctrine/` files of other slices never conflict with this line. In `src/packages.lisp` or another list
  both sides add to, the union (Sonnet, gate proves it; decide and log). In a source file a phase owns: interrupt.

**No landing.** The run never moves `main` or `stable` and never touches the default working copy. After `/audit`,
the user lands the line fast-forward (memory: land main fast-forward only) and promotes (`just promote`).

### The user's live session

The run never promotes, never restarts the user's orrery and never edits `~/.config/orrery`. No restart-state format
changes in this slice, so any commit of the line is safe to promote, but promotion is still the user's.

## Machinery

- **Host gate** (authoritative): `nix develop -c just gate` in the workspace. `nix develop -c just integration` at the
  end of every phase too (cheap; PHASE-06 adds the only river test). `just perturb` once, in charter E, when the
  machine is quiet, with a short `TMPDIR`; a timing row that fails under load is rerun alone before it is believed
  (`mem.fact.orrery.perturb-16way-timing-flake`).
- Output to a file, then read the exit code; a green unit run prints a compile error on purpose.
- **Never run a host gate while pi compiles or edits.** Two compiles at once break each other.
- After an edit to `src/packages.lisp` the first `just lint` can show 2 warnings and the next 0 (ISS-040). Only a repeat counts.
- **Controls** run in a copy of the tree, never the working tree; the copy needs its own `CL_SOURCE_REGISTRY`
  (`mem_01a24b03774773c19f94130edb8df014`). Bound every wait (300 s a control). `TIMED OUT` and `NO RESULT` are not caught.
- A `let` of a special with no `defvar` yet binds it lexically (`mem_01a244663f2670819a8f94f25d8801c3`): land slots,
  stubs and exports with the red tests.
- **pi**: caps 60 requests, 280k context, 900 s, $1. Every `implement` brief names the recipes it may run, forbids
  `integration`, `perturb` and all VCS, asks for an answer by request 35, and gives line ranges. `judgement` briefs give
  ranges, answer by request 22, and forbid `just test`. pi sees only the repo and no pictures; hand it specs and diffs
  under the workspace's `.doctrine/state/slice/041/`.
- **pi's habits** (SL-036): right first time on green when stubs and exports are in place; tests twice as long as
  needed, folded by hand; check every expected value of a red test by hand before the green.
- **Large files**: `t/properties.lisp` (4195), `t/commands.lisp` (3993), `t/context.lisp` (3184), `t/seat.lisp` (2789),
  `src/wm/context.lisp` (1115). Briefs give ranges.
- **One test package** for all files, which also uses `orrery.commands`. A helper named like one elsewhere, or like a
  new command (`reach`, `reach-left`), breaks tests elsewhere: `rg` the name first, and tell pi to.
- **`pi_agent_wait`**: always name run ids.
- **New ids**: let the CLI allocate.
- **Background tasks** are enabled and spawn depth is unset (checked at sketch time): a spawn wakes its parent.

### The river test (PHASE-06)

Runs in `t/modes-headless.lisp` under `just integration`, in the suite's own headless river. Any extra river the
sub-orchestrator starts runs in a runtime directory of its own, `WAYLAND_DISPLAY` and `DISPLAY` unset, a short path;
`.doctrine/state/slice/036/trials-pattern.sh` is the pattern. Never `just nested`. Stop only pids you recorded; never
`pkill`, never find orrery by name. Run the river test 20 times before its commit.

## Per-phase loop (inside a charter)

1. **Phase sheet** via `/phase-plan`: tasks, design sections by heading, the quotes of the phase's ledger rows.
2. Flip `in_progress`.
3. **Red**: the sub-orchestrator lands slots, stubs and exports; pi writes the tests, each failing for its own reason.
4. **Green**: pi, from pasted design text and named functions, or the sub-orchestrator where that is shorter.
5. **Gate** and integration on the host.
6. **Controls** (below), in a copy.
7. **Oracle**: one pi `judgement` run over every EX, VT and VA: which test fails for each clause? Then
   `doctrine slice verify-vt 41`.
8. **Review**: one pi `judgement` run on the diff: the mutation the tests would miss, any copy of an existing helper,
   any reader that takes the wrong history or focus. Findings on a new RV ledger (`--facet implementation`); the
   sub-orchestrator judges them.
9. Repair, gate, commit, flip `completed`, `record-delta`, notes, autonomy log.

VT keywords name the tests. If a test gets a better name, change `plan.toml` with it and log that.

## Phases: how each goes wrong

### A · PHASE-01: stops and one step

| risk | catch |
|---|---|
| Super+arrow changes | `jj diff` of `t/neighbour.lisp` and the bar-press tests shows no removed or edited line (VA-1) |
| `folded` value taken from the wrong stop | a strip stop chosen beside a window stop of the same container's window |
| tie order lost when the pool becomes stops | two stops at equal distance; the earlier wins |
| `bar-item-rects` in local coordinates, or drops the caption filter only in one reader | the property (VT-2) over bars with a non-zero origin and an item with no caption window |
| `subject-window` ignores OWNED or HISTORY order | a container whose most recent window is not owned |

### A · PHASE-02: the reach pool and step

Put design section 2's table and example and section 3's stepping table in the briefs as they are.

| risk | catch |
|---|---|
| the active tab's pane kept as a stop | the example's pool is exactly four stops |
| strip-first applied across the bar's axis, or not from the first step | down from a tab enters the pane; the first step from a focused active tab walks the strip |
| geometry alone used (no strip-first) | the nearer-frame case of DEC-391 |
| a container tab offered from its own window | up from `k1` lands on an outer tab |
| owned or layer filter missing | an unowned tab; a tile and a minimised float's strip |
| suppressed filter left in from `plan-item-rects` | a minimised bar is in the pool |

### B · PHASE-03: the forest

The call-site commit is the sub-orchestrator's own (a brief is longer than the work). `rg` for `evaluate-cell`,
`replan`, `plan-inputs` and `fresh-plan` across `src` and `t` before and after.

| risk | catch |
|---|---|
| a `multiple-value-call` caller gets the shifted values | gate; plus a read of every caller listed in the sheet (VA-1) |
| `unsuppressing` and `restore-item` walk different lineages | the property (VT-1) over containers nested three deep with marks at two levels |
| `unsuppressing` conses a new tree when nothing is set | `eq` result for an open item |
| PREVIEW nil still raises the candidate | a pending switch on an inactive tab; the preview-free plan keeps the tab inactive |
| `:preview` keyword sneaks back | `rg ':preview' src t` empty |

### C · PHASE-04: the switcher reaches minimised windows

Commits: `pending-candidate` via `showing-cell`, `active-cell` guard and `shown-focus` with their tests; `commit-pending`
with the restore; offers, `minimise-item`, `focus-last`; the five rewritten tests and the shaded-float fixture; the
property oracle. **The oracle rewrite goes to Sonnet** (reason: a precise, reader-by-reader transcription of design
section 6's list into a 4000-line file, where pi drifts).

| risk | catch |
|---|---|
| `take-focus` loosened along with `pending-candidate` | `focus-window` on a suppressed window still refused (DEC-328) |
| keyboard follows a suppressed candidate | the A, B, A, C sequence (VT-2), and the pinned-cell case with commit and cancel |
| chrome paints the keyboard's focus | a suppressed candidate: the focus colour and the focused raise go to the candidate (`shown-focus`) |
| commit focuses before restoring | the candidate's mark cleared before the history raise is observable; `user-focus` not called |
| `focus-last` lands on a suppressed offer | history A, suppressed B, open C → C |
| the oracle loosened for every reader | `:focus` and `:cell-window` still reject a suppressed choice; the coverage count is non-zero |
| other switcher tests edited | `jj diff t/` touches only the five, the oracle and the shaded-float fixture (VA-1) |

### D · PHASE-05: the pending step

Commits: the struct, `seat-pending`, resolution in `pending-candidate`; `pending-subject` and commit of a container;
departures; the mid-gesture table; the preview of a minimised stop (EX-9). Put section 4's mid-gesture table in the
brief as it is, with one test per row.

| risk | catch |
|---|---|
| `pending-candidate` reads `seat-history` | it recurses: the test with a container stop pending terminates; `rg` the reader |
| the window or the resolution cached | a container stop whose window closes moves to the next; a covered then uncovered window resolves again |
| unresolved latched | uncover, then release, commits |
| a step dropped like a switch on close | a container step whose current window closes is not ended |
| container restore clears inner marks | a window minimised inside the container keeps its mark (DEC-331) |
| the forest unsuppresses the window, not the container | EX-9's container case: an open sibling under the container is shown |
| an unresolved step captures departures | a display change leaves it in the slot |

## Checkpoint, before charter E

A fresh sub-orchestrator runs it, then goes on to charter E. The diff of PHASE-03 to PHASE-05 (source and tests) against
design sections 4 and 5. Two pi `judgement` threads with different briefs, then one Opus `capsule-worker` (reason: the
cross-reader reasoning below is judgement, and no Codex this run) reading the pi findings and the diff fresh. Findings on
one RV ledger; pi verifies repairs, Opus the final verify.

1. Give a sequence of events (switch or step; two seats; the pinned cell; a minimise, a close, a display change) where the
   keyboard, the shown focus or the plan disagree with design section 5.
2. Which reader takes the stored history where it needs the previewed one, or the reverse?
3. Where can commit restore or focus an occurrence the design says it must not (covered, unresolved, another cell)?
4. Which rule could be removed with every test still green?

### E · PHASE-06: reach

| risk | catch |
|---|---|
| reach measures on the previewed plan | a step from a previewed inactive tab sees it inactive (EX-1) |
| a pending step re-enters the mode | the mode stack depth after a second key |
| the release keymap does not match | its keys carry both modifiers; a fast tap commits |
| a test depends on the root keymap's binding (STD-001) | perturb run with `*reach-keymap*` and the root keymap emptied |
| the river test sleeps | it waits on the focus event; 20 runs green |
| camera test measures after a replan that moved it | the 0..100 view, A 40..80, B 100..140 numbers, exactly |

## Negative controls

Break the rule, see the named test fail, restore, record it in the notes.

| phase | control |
|---|---|
| 01 | ties to the later stop; `folded` always NIL; `bar-item-rects` in local coordinates; caption filter dropped; `subject-window` ignores OWNED; ignores HISTORY |
| 02 | active tab's pane kept; strip-first off; strip-first across the axis; own-container tab offered; owned filter off; layer filter off; suppressed filter on |
| 03 | `unsuppressing` skips ancestors; `restore-item` with its own walk; PREVIEW ignored; stored history not used under PREVIEW nil |
| 04 | `pending-candidate` via `focusable-cell`; `active-cell` follows a suppressed candidate; chrome reads `keyboard-focus`; no restore on commit; restore after the raise; `minimise-item` still drops; `focus-last` takes the second offer as is |
| 05 | resolution without the owned check; window cached at step creation; unresolved latched; step dropped on close; container restore clears inner marks; forest unsuppresses the window; departures ignore a step |
| 06 | reach with PREVIEW t; second key re-enters the mode; keymap releases on Super only; no `entered-keymap`; camera restored on cancel |

## Autonomy envelope (beyond `/super-orchestrator`'s defaults)

- **Decide, log, continue**: phase sheets; a VT's path or keywords; test names; fixtures; the split of a phase's commits;
  union conflicts at a rebase.
- **Defer** (`doctrine backlog new`, or a log line): grouping with the new stops; layer-order and sibling movement over
  minimised windows (IMP-166); glyphs (IMP-118); Super+arrow's strip rule (ISS-055); a preview for a second seat (IMP-075);
  an older fault a review finds.
- **Interrupt**: a focus, preview or commit outcome the design does not give; any change to Super+arrow's behaviour; a
  binding other than Super+Alt+arrow in `src`; any edit under `~/.config/orrery`; any promotion or move of `main`/`stable`;
  a conflict in a source file a phase owns; weakening a control; building DEC-370's held fallback; a phase failing twice.

If a phase is parked: PHASE-02 does not hold up PHASE-03 to PHASE-05; PHASE-06 needs all.

## Hand to `/audit` with

All phases `completed`, bar PHASE-06's VH-1 (the user's feel of leaving a tab); gate, integration and perturb green on the
final tree in the workspace; the controls run; the checkpoint ledger concluded; the autonomy log; the reconcile list (design
section 8's last table); the line's tip, for the user to land.

## Rulings

- Requested (user, 2026-12-18): `/super-orchestrator` in a jj workspace, handover to a fresh seat. No Codex in the plan
  run; none in this run unless the user opts in.

## Run log

One line per phase: commit, gate, oracle, review, repairs, controls, pi cost.

- PHASE-01 · `094a0b9f` · gate 23029/0, lint 0, integration 1249/0 · oracle and review (pi) no behaviour change · RV-253 3 minor, no repair · controls 6/6 · pi $0.22
- PHASE-02 · `b0e092a6` · gate 23090/0, lint 0, integration 1249/0 · oracle and review (pi): 2 gaps · RV-254 2 fixed (tests), 5 tolerated/aligned · controls 8/9, the ninth equivalent · pi $0.25
- PHASE-03 · `51d98d7b`, `1a231578` · gate 23115/0, lint 0, integration 1249/0 · oracle and review (pi): 4 gaps, 1 duplicate filter · RV-255 4 fixed, 2 tolerated, 1 aligned, 1 follow-up · controls 5/6, the third equivalent · pi $0.15
- PHASE-04 · `34032440` · gate 23195/0, lint 0, integration 1249/0 · oracle rewrite (Sonnet); oracle and review (pi): 3 untested sites, 4 minor · RV-256 6 fixed, 1 tolerated, 1 follow-up · controls 10/11, the fifth equivalent; PHASE-03 control 03 now caught · pi $0.33
- PHASE-05 · `0083dacd` · gate 23338/0, lint 0, integration 1249/0 · oracle and review (pi): 2 untested clauses, 1 reading · RV-257 3 fixed, 3 aligned, 2 tolerated · controls 9/12, one equivalent, one probe, one no result (stack) · pi $0.31
- Checkpoint (PHASE-03..05) · `2eb4359c` · gate 23356/0, lint 0, integration 1249/0 · pi A+B, Opus cross-read: 1 defect (a step in a hidden pad survived), 1 vacuous test, 3 gaps · RV-258 4 fixed, 3 aligned, 3 tolerated, F-9 open for the user (RV-257 F-3) · controls 4/4, PHASE-05 01 and 11 re-run caught · pi $0.29
- PHASE-06 · `05d034ac` · gate 23468/0, lint 0, integration 1260/0, perturb all pass (unit 23468/0, integration 1260/0) · river test 20/20 · oracle and review (pi): 4 untested clauses, 2 minor · RV-259 5 fixed, 1 tolerated · controls 8/8 (07 after repair) · pi $0.56 · VH-1 the user's
