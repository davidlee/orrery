# SL-035 orchestration sketch

A working note for the seat that drives this slice to audit. **Not a contract.**
`design.md` and `plan.toml` outrank it. Change it as the run teaches you
something. Durable lessons go to `notes.md`, not here.

Written 2026-12-16 against: design locked (revision 57); plan approved; slice `ready`,
0/6 phases. Agreed by the user the same day; see Rulings.

| | |
|---|---|
| plan | `plan.toml` (6 phases, in order) · `plan.md` (read § Notes before any charter) |
| design | `design.md` (locked; the authority for every criterion) |
| binding rows | `commitment-ledger.toml` (279 rows; `satisfied_by` names the phase) |
| run log | `notes.md` (`## Implementation run`, `## Review passes` and `## Autonomy log` go there) |
| precedent | `../034/orchestration.md` and `../034/notes.md` § Implementation run, § Review passes |

## What is hard about this slice

1. **The drag rules** (PHASE-02, PHASE-03 EX-6). They depend on the order of events
   in a batch and on when each plan was made. The design review read them and ran
   nothing. A test can pass because the drag ended for some other reason.
2. **The keyboard, for every seat** (PHASE-03 EX-4). A second seat is easy to forget,
   and the stored history must stay as it was while the answer changes.
3. **Writes to the flag by accident** (PHASE-05). Seven commands share two movers. A
   reveal one level too low shows the floats when a window is sent to a pad.
4. **Fixtures that hide a fault**: one that drops the flag (PHASE-01), and one that
   redefines the shipped `pin-window` (PHASE-05).

So the effort goes to negative controls, and to tests that see both sides: the drag
that ends beside the same drag that goes on.

## Shape: super-orchestrator, five charters, mostly pi

```
seat (Opus, /super-orchestrator)     hand-backs, escalations, morning report
  └── sub-orchestrator (Opus)        1-2 phases; sheets, gates, commits, doctrine
        ├── pi `implement`           red tests, green code, repairs
        ├── pi `judgement`           per-criterion oracle; review of the diff
        ├── Sonnet capsule-worker    the tables named below; else after pi fails twice
        └── Opus capsule-worker      a diagnosis two attempts missed
  Codex gpt-6.2-sol                  one checkpoint review, after charter C
```

| charter | phases | rows | weight | why grouped |
|---|---|---|---|---|
| A | PHASE-01 | 39 | medium | fixtures and the codec; warms up the machinery |
| B | PHASE-02 | 39 | heavy | the drag rules; subtle, so alone |
| C | PHASE-03 | 103 | heaviest | one behaviour, in several commits; may hand back at a seam |
| — | **checkpoint** (Codex) | | | the last point before a command can hide a tier |
| D | PHASE-04 | 34 | small to medium | commands and the query |
| E | PHASE-05, PHASE-06 | 70 + 16 | heavy + small | moves, `pin`, `unpin`; then the closing runs |

Serial throughout. PHASE-01 and PHASE-02 could run side by side; that saves little
and needs a second workspace. If charter E's context is heavy after PHASE-05, it hands
back and PHASE-06 gets a charter of its own.

## Where: the main copy

`/home/david/dev/orrery`, jj workspace `default`. No other session has changed
`src` or `t` here as of writing; they hold doctrine files only. Two guards:

- **Before each phase**, `jj diff --stat` (the plan's last EN in each phase). Others'
  uncommitted `.doctrine` files are normal. If another session has changed a source
  file the phase edits, stop and escalate. Do not move to a workspace unasked.
- **The user's live orrery loads `.worktrees/stable`**, so nothing here reaches it until
  a promotion. From PHASE-01 on, a promotion of this line brings format 6, and the live
  arrangement is lost at the next restart unless CHR-042 is done first. Between PHASE-03
  and PHASE-05 a floated window can go out of sight. So: **no promotion from this line
  during the run.** The ISS-045 fix is ahead of `main` too; if the user wants it live,
  they promote before PHASE-01.

## Machinery

- **Host gate** (authoritative): `nix develop -c just gate`. Baseline 18235 checks, 0 lint
  warnings (2026-12-16). `nix develop -c just integration`: 1203/1203, 95 s, run for this
  sketch at `de59f873`. "Over its budget" lines are advisory.
- Send output to a file and read the exit code; not through a pipe (`plan.md` § Notes: a
  green run prints a compile error).
- **Never run a host gate while pi compiles or edits.** Two compiles at once break each other.
- `just perturb` once, in PHASE-06, when the machine is quiet. Its logs are in shared `/tmp`.
- After an edit to `src/packages.lisp` the first `just lint` can show 2 warnings and the next
  0 (ISS-040). Only a repeat counts.
- **Controls**: restore byte-identical, `cmp`, then `touch`. A file restored with its old
  time leaves the broken fasl in use (`mem.fact.orrery.asdf-mtime-negative-controls`).
- **pi**: not probed for this sketch; the seat probes at preflight. SL-034 found that `implement`
  runs `just test` and `just lint` (chain them in one call) and `judgement` cannot run
  `just test`. Policy caps: 60 requests, 280k context, 900 s.
- **Every `implement` brief** names the recipes it may run; forbids `integration`, `perturb`,
  `style-independence` and all VCS commands; asks for an answer by request 40; gives line ranges
  (`t/commands.lisp`, `t/restore.lisp` are over 3000 lines; `t/context.lisp`, `t/pads.lisp`,
  `t/seat.lisp` over 2000).
- **`judgement` briefs** give exact ranges and "answer by request 22". SL-034 lost two runs that
  read up to the context cap.
- pi sees only the repo: hand it diffs and specs under `.doctrine/state/slice/035/`.
- **`pi_agent_wait`**: always name your run ids, or it answers other sessions' runs.
- **pi's habits, from SL-034**: right first time on green; red tests come out twice as long as
  needed and repeat helpers. Expect to fold them by hand. Judge its claims that a test "would
  fail" by running the control.
- **Codex**: one use, at the checkpoint. Models listed 2026-12-16; `gpt-6.2-sol` is still current
  for its tier. The seat opens the ledger and records the answers if Codex cannot.
- **Background tasks** are enabled: a spawn wakes its parent when it ends. Spawn depth is unset.
- **VCS**: jj. `jj st`, then `jj commit -m … <paths>`, source first and `.doctrine` separately.
  Never bare `jj commit`, `git stash` or `git checkout`. This replaces the skills' `git commit`.
- **New ids**: other sessions are creating records. Let the CLI allocate, and never reuse an
  id quoted from memory.

## Per-phase loop (inside a charter)

1. **Phase sheet** via `/phase-plan`: tasks, design sections by heading, and the quotes of the
   phase's ledger rows.
2. Flip `in_progress`.
3. **Red**: pi writes the tests with the bare slots and exports they need, so that each fails for
   its own reason and not for an undefined symbol.
4. **Green**: pi implements from pasted design text and named functions. Where the green is
   smaller than a brief, the sub-orchestrator writes it, since the tests came from another hand.
5. **Gate** on the host; integration where the phase's VA-1 asks, and in PHASE-03.
6. **Controls** (below).
7. **Oracle**: one pi `judgement` run over every EX, VT and VA: which test fails for each clause?
   Then `doctrine slice verify-vt 35`.
8. **Review**: one pi `judgement` run on the diff: name the mutation the tests would miss, and
   any copy of an existing helper. Findings go on a new RV ledger; the sub-orchestrator judges.
9. Repair, gate, commit, flip `completed`, `record-delta`, notes, autonomy log.

## Phases: how each goes wrong

### A · PHASE-01: the flag, saved

| risk | catch |
|---|---|
| a fixture drops the flag, so every comparison passes | EX-1 first, with its control, before any codec test |
| a malformed file is refused for another reason | each bad input differs from a good one in this key only; build it through the fixture, not as a literal |
| a demoted overlay keeps its hidden flag | EX-5: a second pinned context and a nameless pad, each saved hidden |
| the saver misses a change in the flag alone | a row in `context-scalar-changes`, which the properties then cover |

The fixtures and the bare slot are one commit, the format another. Order the red: codec, then restore.

### B · PHASE-02: the drag rules

Commit in this order, each green:

1. `wm-rendered-layers` and `shown-layers` (EX-7): mechanical. First a census of readers of the
   old name; `t/drag-headless.lisp` and `t/fixtures/drags.lisp` reach the drag functions too.
2. `same-tiles-p` and `drag-target` (EX-3, EX-4), with the moved float checks.
3. `drag-live-p` with `:owned` and the filtered history (EX-1, EX-2).
4. `zoomed-float-drawn-p` and `settle-drags` (EX-5, EX-6).

| risk | catch |
|---|---|
| a float check is dropped as it moves from `same-tiles-p` to `drag-live-p` | list the checks before and after in the phase sheet; read by hand |
| the history is filtered by "is a float" and not by "is not in the drag's tree" | a history that holds a window from neither |
| only the head of the history is compared | a tile that enters or leaves it, not first |
| the camera rule of ISS-045 is undone | EN-1's two cases stay as they are: ignored for a resize, compared for a swap |
| `drawn-tiers` used for the zoom | the row with a tile and a pin both fullscreen |
| `zoomed-float-drawn-p` asked in `drag-live-in-p` too | it runs before `arrange`, on a stale plan. VA-1: one caller |

VT-2's rows are Sonnet's if pi's first table is loose: exact cases, one row each.

### C · PHASE-03: a tier can be hidden

Commits: the rename of the departures (EX-2); the check in `press-chrome` (EX-7) and
`reveal-float` (EX-8); then the filter, the setter and the seats together. The check in
`press-chrome` needs the filter to show its effect, so its new test lands with the last.
A hand-back is allowed after the small commits, never inside the last one.

Split the red of the last into four runs, all in `t/tier-visibility.lisp`: tiers and ownership
(EX-1, EX-3, EX-12); the keyboard (EX-4, EX-5, EX-13); drags (EX-6); restore and the cases
without code (EX-10, EX-14).

| risk | catch |
|---|---|
| the filter put in `context-layers` | `check-tiles-drawn` answers the same with the floats hidden |
| the pinned cell leaves `shown-cells` | EX-12; the base would then seem to own the pins |
| a test of the keyboard with one seat | each row of EX-4 runs for both; the sheet has the table, seat by row |
| a drag test that passes because the drag ended for another reason | pair each: the same steps without the hide, and the opposite outcome |
| "once the hide is rendered, not before" tested after both | two asserts, one on each side of the render |
| the stale pad plan in a batch with a step | the step and the show go in one batch, not two settles |
| the departures run only when hiding | EX-3: whether or not the value changes; EX-5's second half |

The keyboard table and EX-6 are the place for Sonnet, for exact transcription. Run integration
here, though the plan does not ask: this phase changes what is drawn.

### D · PHASE-04: commands and the query

- `hide-tier` of a hidden tier runs no departures: count them, do not infer.
- `hide-pad`'s present tests pass unedited.
- `*tier-names*` is the only list: the parser, the parameter type and the query read it.
- The document's sample is the output of a run (VA-1), not typed.
- `orrery.asd`: `pads` depends on `tiers`. Check with a cold build; the fasl cache hides a
  missing dependency.

### E · PHASE-05: moves that show their tier

Commits: the fixtures retired with `send-to-overlay`, `pin-window` and their export (EX-1, EX-4);
`transfer-window` and `move-window` (EX-2); `toggle-floating` (EX-3); `focus-window` and the
carries (EX-8); `pin`, `unpin` and the guide (EX-5, EX-6, EX-11).

| risk | catch |
|---|---|
| the fixture redefines the shipped function | EX-1 in the commit that exports the name; `grep` for both `defun`s |
| a reveal inside a mover | EX-7's list, each with the floats hidden beforehand |
| `toggle-selection-floating` calls `move-window` | an overlay's window toggled to a tile leaves the floats hidden |
| the keyboard lost on `unpin` into hidden floats | EX-6; `move-window` keeps its own outer `with-overlay-focus` |
| `pin-window` floats a tile, then refuses | a window that cannot be attached stays a tile |
| the reveal skipped because a pin shows the window already | EX-2 and EX-8, each with such a pin |

EX-13 is one table: command, first call, tier. It is a good piece for Sonnet.

### E · PHASE-06: river and the closing runs

- One headless test, no more (EX-1).
- The full `just perturb` is recorded for POL-002.
- **EX-3, EX-4 and VH-1 are the user's.** They need a promotion, and CHR-042 before the restart
  (EN-2). Prepare CHR-042: check the key and its place against the code as built, and write the
  exact steps. Do not touch the live file. Finish the rest and leave VH-1 open, as SL-034 did.
- The morning report offers the edit that retires the config's own `pin` and `unpin`. It is not made.

## Checkpoint review, after charter C

Scope: PHASE-01 to PHASE-03 as one diff against design sections 2, 3 and 5. Ask:

1. Give an order of events, in one batch or across two, where a drag, the keyboard or a preview
   ends up somewhere the design does not say. Two seats allowed.
2. Which reader of the tiers or of the history disagrees with the filter?
3. Which rule could be removed with every test still green?
4. Forward: what should PHASE-05 reuse, and what would it duplicate?

Codex `gpt-6.2-sol` through `codex:ask`, beside two pi `judgement` threads with different briefs
(events and seats; tests). If Codex is unavailable, the pi threads and one Opus `capsule-worker`
replace it: log that and go on. Repairs to correctness land before charter D.

State when it starts (2026-12-16): PHASE-01 to PHASE-03 completed, last source commit `524d71b4`,
baseline gate 18809, lint 0, integration 1203.

- **The diff**: `798089f9` to `524d71b4`, over `src`, `t`, `docs`. Leave out what other sessions
  committed between: `40d1aff7` (CHR-044: `t/headless.lisp`, `t/directories.lisp`,
  `t/fixtures/directories.lisp`) and `dedfb530` (CHR-028: the integration run split over six
  processes, with lines in `orrery.asd`).
- **Attack first**: `notes.md`, "For the checkpoint review" under PHASE-03, seven items. RV-215 F-7
  (a running window switch still offers a float hidden since it began) waits for this review's word:
  tolerate, fix, or a backlog item.
- **Weakest evidence**, so give it to the pi thread on tests: nobody has reviewed PHASE-03's whole
  diff for copied helpers or tests that cannot fail, since that run hit its context cap. The tests for
  the restored focus (EX-10) and the cases without code (EX-14) were written after the green and have
  no control of their own.
- Briefs need line ranges: two of PHASE-03's nine pi runs were lost to whole-file reads.

## Negative controls

Break the rule, see the named test fail, restore, record it in the notes.

| phase | control |
|---|---|
| 01 | the flag out of `context-facts-equal-p` (EX-1 asks for this one); a demoted overlay keeps its flag; the decoder takes any value; a pad with it false accepted; `build-saved-context` ignores it |
| 02 | the whole history compared; only its head compared; `:owned` ignored; `drag-target` over the whole plan; `zoomed-float-drawn-p` through `drawn-tiers`; `settle-drags` not asking; the camera compared for a resize |
| 03 | the filter in `context-layers`; the pinned cell out of `shown-cells`; the setter without departures, when hiding and when showing; departures for the primary seat only; `press-chrome` without its check; `reveal-float` asking whether the window is in view |
| 04 | `hide-tier` always calling the setter; `show-tier :pad` with no pad answering T |
| 05 | a reveal in `move-to-context`; one in `toggle-floating-in-context`; `move-window` without its outer `with-overlay-focus`; `focus-window` trying the pins before the sequence; `toggle-floating` revealing with the keyboard in an overlay |

## Autonomy envelope (beyond `/super-orchestrator`'s defaults)

- **Decide, log, continue**: phase sheets; a VT's path or keywords; test names; fixtures; the
  split of a phase's commits; Sonnet for the tables named above.
- **Defer** (`doctrine backlog new`, or a log line): an event for visibility (IMP-159); keys that
  carry arguments (IMP-019); anything in the scope's non-goals; the design's § Reconcile owes.
- **Interrupt**: a drag or keyboard outcome that the design does not give or that a test shows to be
  wrong; a change to what orrery sends river beyond hiding a window; a migration from format 5 in
  `src`; any edit under `~/.config/orrery` or to the live restart file; any promotion; weakening a
  control; a phase failing twice.

If a phase is parked: PHASE-02 does not need PHASE-01, nor the reverse. All else is a chain.

## Hand to `/audit` with

All phases `completed`, bar the user's VH-1; gate, integration and full perturb green on the final
tree; the controls run; the checkpoint ledger concluded; each rewritten test listed by phase; the
autonomy log; what reconcile owes (PHASE-06 EX-5); CHR-042's steps; VH-1's instructions.

## Rulings

- Agreed (user, 2026-12-16): `/super-orchestrator`, the main copy, the five charters, the one
  Codex checkpoint.
- One seat drives charters A to C and hands over. A fresh session runs the checkpoint, then D and
  E (user, 2026-12-16).
- RV-216 F-3 is fixed: a swap's target is looked up in the cell's stored plan, the one last drawn, and not in the
  grab's. Design section 3 is corrected (user, 2026-12-16: "i'll take the recommended fix for F-3").
  The sentence was edited in `design.md` directly: the run is locked at revision 57 and `design adopt` refuses. **Do not run
  `design materialise`**, which would undo it. Audit should know that the file and the run differ by this sentence.

## Run log

One line per phase: commit, gate, oracle, review, repairs, pi cost.

- PHASE-01: `e6cf98e5`; gate 18262, integration 1203; oracle all clauses met; RV-211 nine findings (four fixed, five tolerated);
  no repair to `src/`; 13 controls; pi $0.26 in four runs, no Claude worker.
- PHASE-02: `6dbd51ea`, `71101ccc`, `1e9ee4d0`, `b425819e`, repairs `d3cc4d04`; gate 18380, integration 1203; oracle all clauses met;
  RV-212 eight findings (five fixed, three tolerated); 17 controls; pi $0.42 in five runs, no Claude worker.
- PHASE-03: `abb74e2a`, `84158fd4`, `08338091`, repairs `524d71b4`; gate 18809, integration 1203; oracle's weak spots repaired or tolerated;
  RV-215 eleven findings (six fixed, one aligned, four tolerated); 19 controls, run twice; pi $1.10 in nine runs (two spent at the context cap), no Claude worker.
- Checkpoint (RV-216): repairs `b85fee60` (tests), `5b01a157` (F-3); gate 18859, integration 1203; six findings (five fixed, one
  aligned); Codex two turns, pi $0.38 in two runs, one Opus sub-orchestrator.
- PHASE-04: `e2c057c0`; gate 19008, integration 1203; oracle no clause unmet; RV-217 six nits (one fixed, five tolerated); 13 controls, in
  copies of the tree; pi $0.27 in three runs, no Claude worker.
- PHASE-05: `952e3cbe`; gate 19422, integration 1203; RV-218 ten findings (five fixed, four tolerated, F-1 open for the user); 23 controls,
  one equivalent; pi $0.53 in four runs (one spent at the context cap), no Claude worker.
- PHASE-06: `c7ef5cfc`; gate 19422, integration 1213, perturb `all: pass`; RV-219 five findings (four fixed, one tolerated); two controls;
  pi $0.16 in one run. EX-3, EX-4 and VH-1 met by the user on 2026-12-16; `completed`.
