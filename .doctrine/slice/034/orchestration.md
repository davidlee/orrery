# SL-034 orchestration sketch

A working note for the seat that drives this slice to audit. **Not a contract.**
`design.md` and `plan.toml` outrank it. Change it as the run teaches you
something. Durable lessons go to `notes.md`, not here.

Written 2026-12-16 against: design locked (revision 70); plan reviewed (RV-189 and
RV-190 done); slice `ready`, 0/7 phases.

| | |
|---|---|
| plan | `plan.toml` (7 phases, run in **array order**: 01, 02, 07, 03, 04, 05, 06) · `plan.md` (read § Notes before any charter) |
| design | `design.md` (locked; the authority for every criterion) |
| binding rows | `commitment-ledger.toml` (152 governing commitments; rows with a `retires = true` variance no longer bind) |
| harvest | `notes.md` (`## Implementation run` and `## Autonomy log` go here) |
| precedents | `../033/orchestration.md` (latest machinery) · `../031/notes.md` § Implementation run (latest run in a workspace) |

## What is hard about this slice

Nearly all of it is pure code, with no threads and nothing new sent to river.
Two things can go wrong without a failing test:

1. **A site drops or resets a width, and no test names that site.** There are many
   places that rebuild a child. A dropped width looks like a nil one, which is valid.
2. **A test helper drops the width,** so two different trees compare equal and
   the test proves nothing.

So the effort goes to fixtures first, a census of sites, and negative controls.

## Shape: super-orchestrator, five charters, mostly pi

```
seat (Opus, /super-orchestrator)     hand-backs, rebases, escalations, morning report
  └── sub-orchestrator (Opus)        1–2 phases; sheets, gates, commits, doctrine
        ├── pi `implement`           red tests, green code, repairs
        ├── pi `judgement`           per-criterion oracle; review of the diff
        ├── Sonnet capsule-worker    PHASE-01's edit table; else after pi fails twice
        └── Opus capsule-worker      a diagnosis two attempts missed
  Codex gpt-6.2-sol                  one checkpoint review, after charter C
```

| charter | phases | weight | why grouped |
|---|---|---|---|
| A | PHASE-01 | heavy | the child's width and every tree edit (40 commitments); all the rest stands on it |
| — | seat rebases | | brings in SL-033's work on `events.lisp` |
| B | PHASE-02, PHASE-07 | medium + small | everything that reads a child: codec, events, the `tree` query |
| C | PHASE-03 | medium | placement and camera |
| — | **checkpoint** (Codex), then seat rebases | | the last point before a key can set a width |
| D | PHASE-04 | heavy | three kinds of resize: one edge, a selected run, the pointer |
| — | seat rebases | | brings in changes to `commands.lisp`, `packages.lisp`, the perturbation rows |
| E | PHASE-05, PHASE-06 | medium + small | the command, then docs and the closing runs |

Serial throughout: one writer in the workspace. `plan.md` names phases that could
run in parallel. Skip that: it needs more workspaces and saves little.

## Where: the jj workspace `.worktrees/sl-034`

The user asked for a workspace. SL-033 is being implemented in the main copy
(`/home/david/dev/orrery`, jj workspace `default`) by another seat, with its
PHASE-06 to PHASE-09 still to come.

Read first: `doctrine memory show mem.pattern.jj.slice-in-own-workspace` and
`mem.pattern.jj.gate-in-workspace`.

Setup, by the seat at preflight, from the main copy:

1. `jj workspace add .worktrees/sl-034 -r 'default@-'`. Check first with `jj log`
   that `default@-` contains this file's commit and is a phase or doctrine commit.
2. Copy the untracked `.envrc` in, and `direnv allow .worktrees/sl-034`. Check that
   `direnv exec .worktrees/sl-034 env | grep CL_SOURCE` names the **workspace**. If it
   names the root, the gate builds SL-033's tree and tells you nothing.
3. Copy the ignored state: `.doctrine/state/slice/034` (the design run). Then
   `doctrine slice phases 34 -p .` inside the workspace.
4. `doctrine slice status 34 started -p .` there.

Standing rules:

- **The session's working directory is the main copy**, and so is every child's.
  Each charter and brief gives absolute paths under
  `/home/david/dev/orrery/.worktrees/sl-034`, and each Bash command starts with a
  `cd` there. **An edit to the main copy is this run's worst likely accident**,
  since SL-033 owns that tree. After each charter, run `jj st` in both copies.
- **Doctrine verbs** take `-p .`, from the workspace. `record-delta` and `verify-vt`
  still use the main copy's ignored state (`.doctrine/state/slice/034/boundaries.toml`).
  That is known and harmless.
- **New ids are allocated per tree.** Before `review new`, `backlog new` or
  `knowledge new`, compare with the main copy's `.doctrine/<kind>` directory. The
  first memory above says how to skip a taken number.
- **`config/` does not exist in the workspace.** It is an ignored link to the
  user's live config. Do not create it (DEC-314).
- **`QUOTIENT-META.md` is dirty in the main copy.** Put lessons about pi in
  `notes.md`. They move there after landing.
- Other workspaces (`sl-029`, `sl-031`, `stack-tabs` and more) are not this run's.

### Rebasing

Only the seat, and only between charters:
`jj rebase -b @ -d 'default@-'`, from the workspace.

- Check that `default@-` ends a phase of SL-033, not the middle of one.
- A rebase moves bookmarks on rewritten commits. Check `jj bookmark list` before
  and after: this run never moves `main` or `stable`.
- Re-gate after each one. Then re-record deltas:
  `record-delta 34 PHASE-NN --commit <sha> --force`.
- Expected conflicts are unions: exports in `src/packages.lisp`, perturbation rows,
  tests in `t/events.lisp` and `t/restore.lisp`. The seat resolves those and logs them.
- **The real seam is `container-changed-p`** (`src/model/events.lisp`) and
  `deep-copied-tree` (`t/fixtures/events.lisp`). If SL-033 has changed either, an
  Opus worker resolves it, and PHASE-07's two controls must still fail.

Landing (`main`, `stable`, `just promote`) is the user's.

## Machinery

Confirmed in SL-031's and SL-033's runs, **not re-run for this sketch**. The seat
re-probes in the workspace at preflight and records its own baseline.

- **Host gate** (authoritative), from the workspace root: `nix develop -c just gate`,
  about 25 s. `just integration` about 90 s. Send output to a file and grep the result
  lines. SL-033's last counts: gate 16922, integration 1162. "Over its budget" lines
  are advisory.
- **Never run a host gate while pi compiles or edits in the workspace.**
- **SL-033's seat runs gates at the same time.** Full `just perturb` runs from two
  trees have failed under that load and shared `/tmp/orrery-perturb-*.log`
  (SL-013). Check with `pgrep -a river` first. A failure under load is run again once
  when quiet. If it fails then, it is a defect.
- **pi**: `cwd` is the workspace on every call. `implement` runs `just test` and
  `just lint`, chained in one bash call, because two compiles at once break each other.
  `judgement` cannot run `just test`.
- **pi limits**: 60 requests, 280k context, 900 s. Keep the source change and the
  test fallout in separate runs. A run that stopped at a ceiling has usually landed its
  work: check the tree, then continue the session.
- **Every `implement` brief** names the recipes it may run, forbids `integration`,
  `perturb`, `style-independence` and all VCS commands, and asks for an answer by
  request 40. It gives line ranges: `t/properties.lisp`, `t/plan.lisp`,
  `t/commands.lisp` and `t/restore.lisp` are each over 3000 lines.
- **pi cannot read this workspace's jj.** Hand it diffs as files under
  `.doctrine/state/slice/034/`. It cannot see images, sibling repositories or the
  user's config.
- **`pi_agent_wait`**: always name your run ids, or it answers other sessions' runs.
- **Codex**: in SL-031's workspace it could not write a review ledger and did not
  start its pi threads. So the seat opens the ledger, runs two pi `judgement` threads
  itself, and records what Codex answers.
- **Background tasks** are enabled: a spawn wakes its parent when it ends.
- **VCS**: jj. `jj st` before each commit, then `jj commit -m … <paths>`, source first
  and `.doctrine` separately. Never bare `jj commit`, `git stash` or `git checkout`.
  This replaces the skills' `git commit`.

## Per-phase loop (inside a charter)

1. **Phase sheet** via `/phase-plan`: tasks, design sections by heading, and the
   quotes of the phase's governing ledger rows.
2. Flip `in_progress`.
3. **Red**: pi writes the tests, with the bare slots and exports they need, so that
   each fails for its own reason and not for an undefined symbol.
4. **Green**: pi implements from pasted design text and named functions.
5. **Gate** on the host. Integration too in PHASE-02, PHASE-06 and after the last
   change to `src/wm/` or `src/commands/`.
6. **Controls** (below), each restored byte-identical and checked with `cmp`.
7. **Oracle**: one pi `judgement` run over every EX, VT and VA. Ask which test
   would fail for each clause. Then `doctrine slice verify-vt 34 -p .`.
8. **Review**: one pi `judgement` run on the diff. Ask for the mutation the tests
   would miss, and for duplication of existing helpers. Findings go on a new RV
   ledger; the sub-orchestrator judges them.
9. Repair, gate, commit, flip `completed`, `record-delta`, notes, autonomy log.

## Phases: how each goes wrong

### A · PHASE-01: the width and every tree edit

| risk | catch |
|---|---|
| a rebuild site drops the width | **census first**, in the phase sheet: every call of `child`, `child-with`, `fresh-child` and `reitem` in `src/`, each marked keep, reset or new, with the design row that says so |
| `fresh-child` clears the width before its weight-only callers move | one change moves `container-equalised` and `group-children`'s sole sibling to `child-with` |
| `fresh-child` answers the same child at weight 1 | it must now also need a nil width. The test that pins `eq` at weight 1 stays, for a nil width |
| `tree-swap-items` moves the mover's width | it calls `(child-with mover :weight …)`, which now keeps the mover's. The place's width must be passed as well |
| a site calls `child` with three arguments | it compiles and drops the width. The codec's are PHASE-02's: note them, do not fix them here |
| the generator emits only nil widths | EX-1 first; control: count the trials that have an explicit width |
| the temporary containers (`tree-insert-run`, `settle-run`) | EX-8 spells out both outcomes; paste its text into the brief |

Two commits: the literal and fixtures; then the slot and the edits. The design's
edit table, transcribed row by row as tests, is Sonnet's: exact trees, one row each.

### B · PHASE-02: restart file, format 5

| risk | catch |
|---|---|
| a reader still takes the third field as the item | EX-2: one field reader. Grep for `third` and destructuring in `restart-state.lisp` |
| floating entries gain a field | EX-1: they stay three parts. Split the fixtures (EX-5) before the codec |
| the repaired expectations in `t/restore.lisp` lose a check | the diff of that file adds elements and removes none; read by hand |
| format 4 decoded | refused on the header, before the body is read |

Split red into two runs: codec, then restore.

### B · PHASE-07: events and the `tree` query

- `deep-copied-tree` keeps widths **before** the comparison changes. Control: take
  that out, and the "equal copy sends none" test must fail.
- **ISS-042**: `tree-weight-text`, the formatter this phase reuses, prints 10 as `1`.
  Fix it here in a commit of its own, with a test at 10, 20 and 0.5, and resolve the issue.
- `t/commands.lisp` already pins `tree` lines. They pass unedited, since a nil width
  prints nothing.

### C · PHASE-03: placement and camera

| risk | catch |
|---|---|
| a test computes its expectation with the code under test | EX-6: from the literal's fractions |
| the cap is written to the tree | EX-4: the same tree object after evaluating in a second viewport |
| rounding before the running x, so columns drift | exact rationals until placement; a strip of thirds |
| `t/camera.lisp` edited to pass | VA-1 |
| the overflow test overflows in one column | EX-5: each is within the cap, the sum is not |

**Checkpoint after this charter.**

### D · PHASE-04: resize

The pointer gate is the first commit (`plan.md`). Until it is in, a changed handler
lets a drag resize a column, which DEC-311 rules out.

| risk | catch |
|---|---|
| the replay replants to the eligible owner, not the root | EX-2: compare the root, and the sibling columns by identity |
| one of the three pointer searches is missed | requested edge, opposite-edge fallback and replay each get a test that fails without the gate |
| a zero-effect move makes a nil width explicit | EX-5: same container, by `eq` |
| the trade's sum uses stored widths, not effective ones | a pair with one stored width above 2 |
| a drag probes with delta 0, and the handler answers the container | the handler's "no change" answer still claims the edge. The gate must run before the handler |
| `:run-edge` for top and bottom | EX-6: the root itself, so nothing happens |

Red in three runs: pointer, one edge, selected run. If the sub-orchestrator's
context is heavy after the pointer commit, it hands back there.

### E · PHASE-05: the presets command

- `cycle-after` compares with EQ, and equal ratios are not EQ (`plan.md` § Notes).
  Test a computed width, not one taken from the list.
- A `:widths` of nil means disabled; an absent key means the fallback. Test both.
- One refusal for a malformed list, from inside the thunk: count them.
- **The user has uncommitted indentation edits to `src/commands/commands.lisp`** in the
  main copy. They are not in the workspace, so landing may conflict there. Keep this
  phase's diff to that file small, do not reindent, and say so in the morning report.

### E · PHASE-06: documentation and the closing runs

- Full `just perturb` on the host, when the machine is quiet (POL-002).
- EX-2 depends on SL-033. If its stream is not documented yet, add one line to
  SL-033's `notes.md` in a commit of its own; a later rebase may conflict there.
- **EX-4 and VH-1 are the user's.** They need the new build in the user's session.
  Finish everything else and leave VH-1 open. The morning report gives the things to
  try, and the two edits that would replace `strip-width-cycle` in the user's config.
  Offer those edits; do not make them.

## Checkpoint review, after charter C

Scope: PHASE-01, 02, 07 and 03 as one diff against design sections 2, 3 and 6. Ask:

1. Is there any path where a child's width is lost, gained or moved against the
   design's table? Give the edit and the tree.
2. Can any fixture or helper hide that?
3. Forward: what should resize and the presets reuse, and what would they duplicate?

Codex `gpt-6.2-sol`, through `codex:ask`, beside two pi `judgement` threads with
different briefs. If Codex is unavailable, the pi threads and one Opus `capsule-worker`
replace it: log that and go on. Correctness repairs land before charter D.

## Negative controls

Break the rule, see the named test fail, restore byte-identical, record it in the notes.

| phase | control |
|---|---|
| 01 | equalise through `fresh-child`; the group child without its width; a swap that carries the mover's width; a collapse that takes the inner width; the literal printing no width |
| 02 | the decoder dropping the width on a container child only; a format 4 header accepted |
| 07 | `container-changed-p` without the width; `deep-copied-tree` without it |
| 03 | the cap removed; `run-extent` as count times the default width |
| 04 | each pointer search without the gate; the ceiling on the receiver removed; a no-op that stores the effective width |
| 05 | the width looked up with EQ; validation after the edit |

## Autonomy envelope (beyond `/super-orchestrator`'s defaults)

- **Decide, log, continue**: phase sheets; a VT's path or keywords; test names;
  fixtures; splitting a phase's commits; union conflicts at a rebase; the ISS-042 fix.
- **Defer** (`doctrine backlog new`, or a log line): share-rule presets (IMP-018);
  structured `tree` fields (IMP-146); anything in the scope's non-goals; the governance
  edits listed for reconcile.
- **Interrupt**: an edit whose width outcome the design's table does not give; a
  change to what orrery sends river; a migration from format 4; any edit under
  `~/.config/orrery` or to the main copy; weakening a control; a phase failing twice.

If a phase is parked: PHASE-02, PHASE-07 and PHASE-03 need only PHASE-01, so finish
those. PHASE-04 and PHASE-05 need all three, and not each other.

## Hand to `/audit` with

All phases `completed`, bar the user's VH-1; gate, integration and full perturb green
on the final tree; the controls run; the checkpoint ledger concluded; each rewritten
test listed by phase; the autonomy log; VH-1's instructions; the workspace line's tip
for the user to land. After landing, deltas must be recorded again
(`mem_01a2533bf50f7300890b7da79fb610ec`).

## Rulings

- `/super-orchestrator`, in a jj workspace (user, 2026-12-16).
- `config/` is outside the slice (DEC-314).
- SL-033's switch from Codex to DeepSeek was for that run only (user, 2026-12-16), so
  this sketch uses Codex once. The user has seen neither that choice nor the charters
  as a question: a word from them changes either.

## Run log

One line per phase: commit, gate, oracle, review, repairs, pi cost.

- PHASE-01: `5e920619`, `3c3e8801`; gate 17337; oracle all clauses met, three test gaps closed; RV-194 seven
  findings (six fixed, one tolerated); no repair to `src/` beyond docstrings; pi $0.44 in six runs, one Sonnet.
- PHASE-02: `bee2311c`, `930b83df`; gate 17677, integration 1199; oracle all clauses met, four test gaps closed; RV-198 eight
  findings (five fixed, three tolerated); no repair to `src/`; pi $0.45 in six runs, no Claude worker.
- PHASE-07: `7da85253` (ISS-042), `ebbdaf2d`; gate 17696, integration 1199; oracle all clauses met; RV-200 seven findings (four
  fixed, two tolerated, one follow-up); one control failed to bite and its test was repaired; pi $0.19 in three runs, no Claude worker.
- PHASE-03: `e1f3ee9c`; gate 17748, integration 1199; oracle all clauses met, two test gaps closed; RV-201 eight findings (five
  fixed, three tolerated, two of those refuted); in `src/` only docstrings repaired; fifteen controls; pi $0.29 in four runs, no Claude worker.
- PHASE-04: `8c0876e8` (RV-202's tests), `6fa6e76f` (pointer), `304e0a04` (keys); gate 17972, integration 1203; oracle all clauses met; RV-203 nine findings (five
  fixed, four tolerated, one of those refuted); the review named three mutations that no test would see, and each has a test now; 21 controls; pi $0.46 in five runs, no Claude worker.
- PHASE-05: `abddcd44`; gate 18236, integration 1203, its own perturbation green; oracle all clauses met; RV-204 ten findings (seven fixed, three tolerated, one of those refuted); two
  controls or mutations bit nothing at first, and each has a test now; 17 controls; pi $0.23 in three runs, no Claude worker.
- PHASE-06: `0e278633`; gate 18236, integration 1203, full perturb `all: pass`; claims and criteria checked in one run; RV-205 nine findings (six fixed, three tolerated); pi $0.05 in one run,
  no Claude worker. EX-4 and VH-1 are open, the user's.
