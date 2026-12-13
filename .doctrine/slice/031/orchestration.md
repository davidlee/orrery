# SL-031 orchestration sketch

A working note for whoever drives this slice to audit. **Not a contract.**
Change it when the run teaches you something. Durable lessons belong in
`notes.md`, not here.

Written 2026-12-13. State at that point: design locked (run revision 49); plan
reviewed (RV-140 and RV-141 both concluded, all findings verified); phase
sheets materialised with only their objectives; slice status `ready`, 0/6
phases done.

| | |
|---|---|
| plan | `plan.toml` (6 phases, run in id order) · `plan.md` (rationale, interim states, the plan-time SL-029 re-check) |
| design | `design.md` (locked; the authority for every criterion) |
| binding rows | `commitment-ledger.toml` (154 commitments, 44 proofs, 2 variances) |
| runtime | `phases/phase-NN.{md,toml}` (scratch, regenerable) |
| harvest | `notes.md` (durable findings; `## Implementation run` and `## Autonomy log` go here) |

## Shape: super-orchestrator, five charters

```
seat (Opus, /super-orchestrator)          hand-backs only; rebases; escalations; morning report
  └── sub-orchestrator (Opus)             1–2 phases; phase sheets, gates, commits, doctrine
        ├── pi `implement` (deepseek-flash)    default: tests, code, repairs
        ├── pi `judgement`/`review`            first-pass review, criterion oracle, checkpoint threads
        ├── Sonnet capsule-worker              exact-fixture red tests (below); a pi task failed twice
        └── Opus capsule-worker                PHASE-05 oracle-independence review; a failure two attempts missed
  Codex                                     run by the user in another terminal (this account is out
                                            of quota); the run waits for it after charter B.
```

| charter | phases | weight | why grouped / split |
|---|---|---|---|
| A | PHASE-01, PHASE-02 | heavy | 01 is additive and small (`tree.lisp` primitives); 02 needs them at once. 02 is the riskiest representation change: slot, invariant, stamping pair, the one `commands.lisp` argument, ISS-037 |
| B | PHASE-03 | medium-heavy | removes the level arithmetic; `item-after-edit`, `kept-run`, unwrap. **Checkpoint review after.** |
| C | PHASE-04 | heavy | `tree-gather` token, then every consumer (`edit-run`, `release-run`, `group-selection`) as one unit |
| D | PHASE-05 | heavy | the generated property, structural oracle, rekey controls, branch counts |
| E | PHASE-06 | medium | re-check against the landed SL-029 code, eql sweep, boundary diff, lint/unit/integration/perturb |

Serial throughout: each phase consumes the one before it (plan.md § Sequencing).
If a charter's sub-orchestrator nears its context budget after its first
phase, it hands back early and the seat charters the rest.

## Machinery (confirmed 2026-12-13; re-confirm at preflight)

- **Workspace.** jj workspace `sl-031` at `.worktrees/sl-031`. Base: a merge
  of SL-029's tip `ed372442` (14/14 phases, halted before audit) and main at
  the SL-031 design lock `2bc2b573`. The plan stack sits on that merge. Read
  `mem.pattern.jj.slice-in-own-workspace` and `mem.pattern.jj.gate-in-workspace`
  (`doctrine memory show <key>`). `.envrc` is already copied in and allowed;
  check `direnv exec . env | grep CL_SOURCE` names the workspace.
- **Ignored state lives only here.** `.doctrine/state/slice/031` (design run,
  phase status) and `.doctrine/slice/031/{phases,research}` were copied or
  made in the workspace. Run every doctrine verb from the workspace with
  `-p .`. `record-delta 31 PHASE-NN --commit <sha> --force` after the
  `completed` flip (shas change on each rebase).
- **Id allocation is per tree.** Before `review new` / `backlog new` /
  `knowledge` here, compare with `ls /home/david/dev/orrery/.doctrine/<kind>`
  and the SL-029 workspace's. Skip a taken number by making the empty
  directory first (memory gives the recipe).
- **Host gate** (authoritative): `nix develop -c just gate` from the
  workspace root. Baseline on the rebased base: see § Run log. Also
  `nix develop -c just integration` and `just perturb` (PHASE-06; earlier
  where a phase's criteria say so). Never run a host gate and a pi compile at
  once in this tree (shared `~/.cache/common-lisp`).
- **pi.** `cwd` = `/home/david/dev/orrery/.worktrees/sl-031` on every call.
  Re-probe the `read` and `write` forms there once at preflight (just, sbcl;
  the jail lacks `jj` and `nix`, so pi lints with `scripts/lint.lisp`). A pi
  green is a hint, never evidence. pi is blind and cannot see `~/.config`;
  nothing in this slice needs either.
- **VCS.** jj. Commit by explicit path (`jj commit -m … <paths>`), never bare.
  Source per phase, then `.doctrine` separately with a useful message. Never
  `git stash`/`git checkout`.
- **Background tasks / spawn depth**: check at preflight
  (`CLAUDE_CODE_DISABLE_BACKGROUND_TASKS`, `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH`
  were unset at sketch time: spawns run in the background; depth allows
  capsule-workers).

### Following SL-029

SL-029 is in audit and reconcile, in `.worktrees/sl-029`. Its repairs may
touch shared files: `src/commands/commands.lisp`, `src/model/tree.lisp`,
`t/properties.lisp`, `t/fixtures/wm.lisp`, `src/packages.lisp`.

- **Between charters only**, the seat checks `jj log -r 'sl-029@-'` and SL-029's
  `::sl-029@ ~ ::<current base>`. If it holds new commits, rebase the merge
  onto them: `jj rebase -s <merge commit> -d <new sl-029 tip> -d 2bc2b573`.
  Use the merge's *current* commit id (`jj log -r 'parents(roots(2bc2b573..@ ~ ::sl-029@))'`
  or read it from `jj log`); an obsolete id rebases a stale copy and leaves the
  change divergent (happened at sketch time; repaired by abandoning the copy).
  Re-gate after every rebase.
- Expected conflicts: list unions (exports, asd components, fixtures). Semantic
  seams to check by hand: `edit-through-seat-selection` (PHASE-02's argument),
  `selection-in-tree` callers, anything that builds a `seat-selection`, and
  `tier-chrome`/`outlined-items` (PHASE-06/EN-2's dispositions).
- When SL-029 lands on main, rebase the line onto main instead (one parent).
- **Landing is the user's.** Do not move `main`, and do not run `just promote`.

## Model use

Per `MODELS.md`: Claude limits are the binding constraint, Codex is scarce,
deepseek is cheap.

| who | does | does not |
|---|---|---|
| pi `implement` | red tests, code, repairs, mechanical test rewrites (PHASE-02/EX-8, PHASE-03/EX-10) | judge its own diff; touch `.doctrine/**` |
| pi `judgement`/`review` | per-phase oracle (every EX/VT/VA, pass/fail with the command run); first-pass review; checkpoint threads | raise ledger findings (the sub-orchestrator does) |
| Sonnet `capsule-worker` | red tests whose criteria give exact trees and exact outcomes: PHASE-02/EX-12–EX-14, PHASE-04/EX-6–EX-7, PHASE-05/EX-6 and the rekey controls (VA-1). A pi task that failed twice. | design choices |
| Opus `capsule-worker` | PHASE-05 review: the oracle never calls the code under test, and survival derives from input structure, not output ids (VA-1, VA-2; RV-136 F-7, RV-141 F-3). A failure two attempts missed. | routine work |

Each Sonnet/Opus spawn states its reason in the hand-back.

## Per-phase loop (inside a charter)

1. **Phase sheet**: `/phase-plan`. Tasks; a reading list given as **design
   line spans**; the ledger rows for this phase
   (`grep -n 'PHASE-NN/' commitment-ledger.toml`); STOP conditions.
2. **Flip** `in_progress`.
3. **Red**: tests first; the sub-orchestrator sees each fail *for the stated
   reason* (a type error, a lost outline, the wrong anchor), and records it
   where a VA asks (PHASE-02/VA-4, PHASE-03/VA-2, PHASE-04/VA-2). Tests the
   plan names as green guards (PHASE-04/EX-7 empty-member cases) are shown
   green before the change, not red.
4. **Green**: pi implements from pasted spans, named files and test names.
5. **Gate**: the sub-orchestrator runs `nix develop -c just gate` itself.
6. **Verify**: one pi oracle over every criterion; then
   `doctrine slice verify-vt 31 -p .`.
7. **Review**: one pi `review` of the diff against the design span: *is this
   the rule the design states, and is any test green for the wrong reason?*
   Findings go on a fresh RV ledger.
8. **Repair** with a fresh pi worker; gate again; flip `completed`;
   `record-delta`; notes and autonomy log; commit source, then `.doctrine`.

**Negative controls** wherever a phase adds a guard: break it, watch the
named test fail, restore it byte for byte. At minimum:
- PHASE-01: `same-item-p` with `eql` replaced by `eq`;
- PHASE-02: `selection-in-tree` returning a rebound selection for a stale one;
- PHASE-03: `item-after-edit` without the identity step (falling straight to
  the replacement);
- PHASE-04: `release-run` without the `tree-rename` to nil;
- PHASE-05: the plan's two rekey mutants (VA-1), with the no-token assertion
  disabled.

## Checkpoint review (one, after charter B)

After PHASE-03, both container-edit primitives exist (`item-after-edit`,
`kept-run`), and PHASE-04 and PHASE-05 consume them. This is the cheapest
point to fix their API, and to tell later briefs what to reuse.

- **Codex review, and the run waits for it (user ruling 2026-12-13).** After
  charter B hands back, the seat sends an **urgent** push notification
  (user, 2026-12-13: "send an urgent notification when it's time"; the tool
  has no urgency flag, so lead the message with `URGENT SL-031: Codex
  checkpoint review needed`) and prints a
  ready-to-paste Codex brief: the three threads below, Codex driving its own pi
  threads (`quotient help leash`), synthesising, and recording on an RV ledger
  it opens (raiser `checkpoint`; mint the id per § Machinery). Charter C does
  not start until the user hands the review back. The seat may meanwhile run
  the pi threads below as a second input. Threads, cwd = the workspace, over
  `jj diff -r <base merge>..@`:
  1. conformance: DEC-274..277 and the design spans against the code;
  2. repetition and cohesion: identity comparisons that bypass `same-item-p` or
     `item-in-tree`, a second lineage walk, level arithmetic left behind;
  3. test quality: green for the wrong reason, fixtures not reused (STD-003).
  The charter-C sub-orchestrator adjudicates the Codex findings (`/feedback`;
  an Opus capsule-worker for contested ones), disposes them on the ledger, and
  repairs correctness defects before starting PHASE-04. The user returns
  Codex's verify pass the same way; conclude the ledger before audit.

Disposition of the checkpoint findings:
- correctness defects: repair before PHASE-04;
- an in-slice refactor that keeps design-named symbols: the next charter's
  first commit;
- a rename or reshape of a design-named symbol, or a change outside the
  slice's files: deferred to the audit review (Autonomy log);
- forward notes go into PHASE-04/05 sheets as reuse instructions.

## Phases: what each needs and how it goes wrong

### A1 · PHASE-01 — identity primitives (`src/model/tree.lisp`)

Additive. `same-item-p`, `item-in-tree` (exported), `tree-rename`,
`tree-group &key id` with a second value; `:test #'eq` at the former
`tree.lisp` :157 :223 :469 :472 :611 (cite by symbol: lines drifted).

| risk | catch |
|---|---|
| `tree-group`'s first value changes and breaks its callers | EX: callers unchanged; full gate |
| an `eq` site missed or one changed that compares ids | VA-1's grep; the sites listed in notes § Harvest |
| `item-in-tree` matches by id across kinds (a window vs a container) | VT cases with a window and a container sharing nothing but shape |

### A2 · PHASE-02 — the anchor item and the stamping pair

The slice's representation change. Read the DEC-275/DEC-276 sections and
`design.md` § Code impact for `selection.lisp`.

| risk | catch |
|---|---|
| a construction stores an item off the focus's lineage | EX-2 invariant; EX-14 (focus removed by the edit gives nil, RV-141 F-1) |
| `selection-in-tree` still rebinds a stale or unfitting selection | EX-10, EX-12 (red first, VA-4); negative control |
| the interim conversion leaks beyond `selection-after-edit`/`-after-unwrap` | EX-6; VA-2 reads `jj diff t/` against EX-8/12/13/14 |
| `selection-level`'s exported contract drifts | EX-4, VT-1 |
| the `commands.lisp` call site edited beyond the one argument | EN-2, EX-11, VT-5; diff of `src/commands/` is one line |
| a test rewritten beyond EX-8's list | VA-2 |

ISS-037 (a no-op edit revives a void selection) is fixed here: EX-13.

### B · PHASE-03 — container edits keep the item or its replacement

`item-after-edit`, `kept-run`, `unwrap-containers`/`unwrap-selection`; the
old arithmetic deleted. **EN-2: the phase sheet lists the tests that move to
the `stamped` fixture or `container-with-rule` before any code changes.**

| risk | catch |
|---|---|
| a test "fixed" by switching its fixture when the behaviour changed | EN-2's list is fixed before code; anything outside it is an interrupt |
| identity found off the focus's lineage | EX-1; EX-6's off-lineage case |
| `:absent` rollback returns a partly unwrapped tree | EX-4/EX-8; tree and selection `eq` to the inputs |
| VA-2's "already passes by construction" used to skip red | the phase notes name each, with why; the sub-orchestrator checks each |

### C · PHASE-04 — movement keeps the item or nothing; fresh containers named by their maker

`tree-gather` returns a token; `edit-run`, `release-run` (rename to nil after
UNGROUP), `group-selection` (`tree-group`'s second value). One unit.
EN-2: `t/span-commands.lisp` is a design-target selector (RV-141 F-6).

| risk | catch |
|---|---|
| the gather token leaks into a stored tree | PHASE-05/EX-7 later; here, a test that the released tree holds no token |
| the rebuilt-anchor move still signals the old `TYPE-ERROR` | EX-6's fixture, red first (VA-2, RV-141 F-2) |
| the empty-member guards change behaviour | EX-7: green before and after |
| a retained run wrapper gets a token, not a WM-minted id | EX-8/VT-3 in `t/span-commands.lisp` |

### D · PHASE-05 — the selection-contract property

`random-edit` gains unwrap; a structural oracle; rekey witnesses; branch
counts (EX-5) including a retained-container run move. **Opus review of the
oracle** (above) before the phase closes.

| risk | catch |
|---|---|
| the oracle calls the code under test, or reads output ids | VA-2, by reading; Opus review |
| rekey controls pass on the no-token check alone | VA-1: no-token assertion disabled for the control; each must fail the survival assertion |
| branches the generator never reaches | EX-5 counts; EX-6 names the two unreachable ones as named tests |
| the property's inputs relaxed until it passes | interrupt (weakening a negative control) |

### E · PHASE-06 — the landed SL-029 code; closing gates

EN-1 already holds on this base (SL-029's PHASE-07 and the RV-137 F-1
correction landed at `c55057fa`, an ancestor). EN-2's four dispositions were
first recorded at plan time against `caa2fae8`. **Re-record them against the
base at the time** (after the last rebase), noting any change.

| risk | catch |
|---|---|
| SL-029's audit repairs changed a disposition | EN-2 re-read on the final base |
| the slice boundary grew (other callers of `edit-through-seat-selection`, readers of private slots) | EX-7; VA-4 reads `jj diff -r <base merge>..@ --stat` and the named sites |
| perturbation fails on a selection fixture shared with SL-029 | `just perturb` (POL-002); SL-029's PHASE-09 hit a name collision across suites |

## Autonomy envelope (beyond `/super-orchestrator`'s defaults)

- **Decide, log, continue**: phase sheet content; a VT's path or keywords; test
  helpers in `t/fixtures/`; a symbol or line slip in the design; the order of
  tasks within a phase.
- **Defer**: anything outside the slice's files → `doctrine backlog new`.
  Governance edits owed at reconcile (design § Code impact and governance) are
  not done here.
- **Interrupt**:
  - any change to selection lifetime (the slice title says it is unchanged:
    DEC-083 voiding on focus change stays);
  - a change to `seat-selection` beyond the slots EX-1 names;
  - an edit in `src/commands/commands.lisp` beyond PHASE-02/EX-11's argument;
  - a test rewrite outside the classes the plan allows;
  - weakening the property's oracle, its inputs, or a negative control;
  - a rebase conflict at a semantic seam the seat cannot settle by reading both sides;
  - a phase failing after two charters.

## Hand to `/audit` with

All six phases `completed`. Lint, unit, integration and perturb green on the
final tree. Also:
- the checkpoint RV, and any Codex findings;
- PHASE-06's dispositions as re-recorded;
- the autonomy log;
- every existing test rewritten, listed by phase;
- the refactors deferred to the audit's slice-wide review;
- the workspace line's tip, for the user to land after SL-029.

## Run log

One line per phase: commit, gate, oracle, review, repairs.

- Baseline (2026-12-13, base merge on SL-029 `ed372442`): `nix develop -c just gate` green, 14494/14494 checks, lint 0 warnings. Integration and perturb not yet run on this base (preflight).

- PHASE-01: `79b88f40`; gate 14569/14569, lint 0; oracle PASS (after repair); RV-148 F-1,F-2,F-4..F-6 fix-now, F-3 escalated; NC same-item-p equal→eq red.
- PHASE-02: `fa6583fa`; gate 14587/14587, lint 0; oracle 26/26 PASS; RV-149 F-5 fix-now, F-1/F-4 tolerated, F-2/F-3 escalated; NC stale-rebind → 5 red; VA-4 red recorded in notes.
- PHASE-03: `8473414a`; gate 14647/14647, lint 0; oracle 22/22 PASS; RV-150 F-1..F-8 fix-now (test integrity, docstring, `selected-lineage`), F-9 tolerated, concluded; NC identity step removed → 5 red; EN-2 six tests by probe; D1 (DEC-073 test to `stamped`).

- Checkpoint (charter C): `683cbb6f`; gate 14659/14659, lint 0; RV-148 F-3, RV-149 F-2/F-3 fixed per rulings; RV-151 F-2..F-6, F-9 fixed, F-1 deferred to audit (plan wording), F-7 forward note (done in PHASE-04), F-8 tolerated; RV-151 open for Codex verify.
- PHASE-04: `7b2b62eb`; gate 14698/14698, lint 0; oracle all PASS; RV-152 F-1, F-4, F-5 fixed, F-2 aligned, F-3 tolerated, concluded; NC `release-run` without `tree-rename` → 2 red; VA-2 red recorded in notes.
- PHASE-05: `ab9be712`; gate 14730/14730, lint 0; oracle all PASS; Opus review of the oracle (VA-1/VA-2 hold; F-1, F-2 major, fixed); RV-153 F-1..F-4, F-6, F-7, F-9..F-11 fixed, F-5/F-8 tolerated, concluded; NC rekey mutants (token check off) → `:survivor-lost` red; RV-148/RV-149 verified and concluded.

- PHASE-06: `a36b7022` (test only, RV-154 F-2); on the stack over SL-029 `7d8c62af` + main `875c885a`. Final tree: gate 14726/14726, lint 0, integration 1112/1112 (run on the tree before `a36b7022`, which touches only unit tests; 86.8 s over its 75 s budget), perturb all pass (re-run after `a36b7022`). Oracle all PASS; EN-2 four dispositions re-recorded unchanged (notes § Implementation passes (charter E)); RV-154 F-2 fixed, F-1 tolerated, F-3/F-4 aligned, concluded; `verify-vt` PHASE-01..06 PASS.
- RV-151 F-3 (contest response, 2026-12-14): `e9b64add` (test only); gate 14726/14726, lint 0; mutants: kept discarded, kept revived on the container, `tree-move` identity → all red; F-3 disposed fix-now with evidence, await raiser.

### Audit hand-off (charter E, 2026-12-14)

- **Phases**: 6/6 `completed`. Source commits: PHASE-01 `4b815821`, PHASE-02 `61514387`, PHASE-03 `14a421ea`, checkpoint `9eea8107`, PHASE-04 `760c22a8`, PHASE-05 `17c98eec`, PHASE-06 `a36b7022`. Line tip: `a36b7022`'s doctrine successor (see `jj log`), for the user to land.
- **Reviews**: RV-148, RV-149, RV-150, RV-152, RV-153, RV-154 concluded. RV-151 (checkpoint) active, awaiting the raiser: the user's Codex verify pass.
- **EN-2 dispositions** as re-recorded: notes § Implementation passes (charter E). All four unchanged; (c) notes SL-029's `drawn-tiers`.
- **Existing tests rewritten, by phase** (pi read of per-commit `t/` diffs, spot-checked against the notes):
  - PHASE-01: none.
  - PHASE-02 (EX-8): `t/selection.lisp` helpers `selection-at` (rebuilt on `selection-of`), `level-of` and `marked-keeping-id` (deleted; `selection-level`, `stored-from`); tests `raise-from-void-gives-level-one`, `raise-goes-one-level-up-from-the-selected-level`, `raise-stops-at-the-root`, `raise-and-lower-name-the-focus-when-the-selection-did-not-apply`, `raised-and-lowered-selections-store-the-given-tree-and-history`, `acting-keeps-the-selection-at-its-level-for-the-new-tree-and-history`, `acting-from-a-nil-or-void-selection-…`, `collapse-of-the-selected-container-lowers-the-selection-to-its-replacement`, `collapse-above-the-window-lowers-the-selection-by-one-level`, `an-edit-without-collapse-keeps-the-level`, `selection-of-a-container-outlines-that-container`, `selection-of-the-window-is-level-zero`, `a-predicate-sends-the-edit-to-the-first-container-…`, `a-nil-selection-has-no-tree`; renamed `a-selection-stored-against-a-copied-tree-still-applies` → `a-selection-carried-across-the-stamp-still-applies`, `a-run-stored-against-a-copied-tree-still-applies` → `a-run-carried-across-the-stamp-still-applies`, `a-selection-stored-against-a-new-tree-keeps-its-window-and-history` → `a-selection-carried-across-the-stamp-keeps-its-window-and-history`; `t/span.lisp` `grouping-the-folded-tab-group-keeps-both-tabs-intact`.
  - PHASE-03 (EX-10, D1): `with-deep-tree` gains `:stamped`; to stamped fixtures: `non-root-collapse-leaves-a-resolvable-selection`, `acting-keeps-the-selection-at-…`, `collapse-of-the-selected-container-…` (the DEC-073 test, D1), `collapse-above-the-window-…`, `an-edit-without-collapse-keeps-the-level`, `a-predicate-sends-the-edit-to-the-first-container-…`.
  - Checkpoint (user rulings RV-148 F-3, RV-149 F-2/F-3; RV-151): `selection-at` asserts its inputs; `resolver-for-a-focus-not-in-the-tree-is-nil` (clause dropped); `collapse-of-the-selected-container-…`, `selection-of-a-run-reads-from-item-to-end` (assertions added); helper `is-outline-kept-through-moves` (on `stamped`); `a-selection-that-no-longer-applies-stays-void-through-a-move`; `t/span.lisp` `shrinking-a-run-keeps-its-anchor-and-level` (sibling `d`).
  - PHASE-04: `t/span-commands.lisp` `move-up-on-a-run-keeps-it-side-by-side-and-selected` (id and survivor assertions).
  - PHASE-05: `t/commands.lisp` `unwrap-keeps-the-focus-and-selects-the-surviving-parent` (parent-id witness, EX-8); `t/properties.lisp` helpers `random-edit`, `apply-edit` (`:unwrap`).
  - PHASE-06: none pre-existing (two PHASE-04 tests lost tautological checks).
- **Refactors and questions deferred to the audit**: RV-151 F-1 (PHASE-03/EX-10 says the DEC-073 test passes unchanged; under the design it moves to `stamped`); RV-151 F-8 (`move-selection` in `src/model/direction.lisp` re-walks the lineage); RV-153 F-5 (unit 6.1 s over 5 s) and integration 86.8 s over 75 s; PHASE-05 move-oracle abstention on strict ancestors (design gives no rule); PHASE-06/EX-7's wording ("only `edit-through-seat-selection`") against the user-allowed `group-<side>` line; RV-154 F-1 (`nth nil` guard in `selection-in-tree`, tolerated). The autonomy log in `notes.md` carries each with its tier.

## Open (for the user)

- None. Codex checkpoint: the run waits for the user's Codex review after
  charter B (user, 2026-12-13: "yeah wait on my codex review").
