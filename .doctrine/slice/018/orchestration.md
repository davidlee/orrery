# SL-018 orchestration sketch

The seat (`/super-orchestrator`) owns this file and updates it during the
run. It is a starting point, not a contract. Authority stays in `design.md`
(locked, run revision 47), `plan.toml` (five phases, execution order
01 → 02 → 05 → 03 → 04) and `commitment-ledger.toml`. Precedent: SL-017's
run (`.doctrine/slice/017/orchestration.md`, its notes § Implementation run).
This sketch reuses its standing facts and states what differs.

```
seat (super-orchestrator)                                   fork: .worktrees/sl-018 (git worktree, own branch)
  ├── preflight  fork · quotient probe in the fork · baseline · slice started
  ├── C1  PHASE-01      pure model (seat drives directly, /pi-orchestrate)   S tests, pi code, own review
  │        ── land C1 (seat + user) ──
  │        ── GATE: SL-017 PHASE-07 completed ──
  ├── C2  PHASE-02      the move between cells                               S tests, pi code, Codex review
  ├── C3  PHASE-05      fault tests (signalling minter, codec round trip)    S tests, sub-orch fixes, pi review
  └── C4  PHASE-03, 04  commands + kept outline; headless case, all gates    S tests, pi code, pi review
        each Cn = a fresh sub-orchestrator (agent type `sub-orchestrator`)
```

**Order: serial.** Nothing in the slice is parallel (plan.md).

## What differs from SL-017's run: a worktree, and a concurrent slice

SL-017 is executing in the main working copy (at sketch time: C5, PHASE-07),
with uncommitted edits there. Running SL-018 in the same copy would make
every SL-018 `just gate` compile SL-017's half-done tree, mid-red included.
So SL-018 runs in a git worktree fork **inside the repo root**:

- Fork: `doctrine worktree fork --base <@- sha> --branch sl-018 --dir
  .worktrees/sl-018` (via `/worktree`; it owns the guards). `.worktrees/`
  is gitignored and under the quotient-allowed root `/home/david/dev/orrery`,
  so pi workers may run there (`cwd` = the fork). A fork outside the root
  would be refused.
- Separate source path ⇒ separate ASDF fasl cache under
  `~/.cache/common-lisp`: the SL-017 caveat "never run a host gate and a jail
  compile at once" applies only within one tree.
- All commits in the fork are on branch `sl-018`; no `jj` in the fork
  (git worktree; commit with `git commit <paths>`, explicit paths).
  `.doctrine/` authored state is written **in the main copy** via the CLI
  (status flips, verify-vt, record-delta, notes), never in the fork.

### Landing (seat, with the user) — the sharp edge

Memory `mem.pattern.jj.git-branch-delete-hides-unpromoted`: deleting a fork's
git branch (incl. `doctrine worktree gc`) makes jj abandon every commit only
that ref reached — it hid ~30 commits on 2026-12-07. Rules for this run:

- Hand back each charter's work as the `sl-018` branch tip. **Never** gc
  the fork, `git branch -D`, or `git worktree remove` during the run.
- Never rebase SL-017's live `@` onto the fork.
- Landing is a seat act with the user present: bring `sl-018`'s commits onto
  the working line (e.g. `jj rebase -s <first sl-018 commit> -d <current @->`
  then move `@`'s parent, or as the user prefers), checking
  `git merge-base --is-ancestor <tip> main`-style reachability before any
  ref is deleted, and deleting bookmarks only via `jj bookmark delete`.
- **Trigger (user ruling, 2026-12-07):** the user says when SL-017 PHASE-07
  is done; then the seat merges `sl-018` (PHASE-01) onto the working line
  and starts PHASE-02. Until that word, C1's work stays on `sl-018`.
- Land after C1 (so the fork for C2 starts from a line that has both
  PHASE-01 and SL-017 PHASE-07), and after C4. Expect a merge point in
  `src/packages.lisp` (both slices export into it every phase).
- After landing C1, re-fork (fresh branch, e.g. `sl-018-b`) from the new
  line for C2..C4 rather than rebasing the old fork.

## Preflight (seat, human present)

1. **Plan ready (blocks).** Slice `ready`, phases materialised (done at
   `81b15f29`). Flip to `started` before C1.
2. **Fork** as above, from the current `@-` (must contain `81b15f29`).
3. **quotient in the fork.** Write form with `cwd` = the fork:
   `just test` count equals the host's in the fork; `just lint` 0 warnings.
   SL-017's probe found no form gaps; re-probe only that the fork path is
   accepted and the suite runs there.
4. **Baseline** on the host, in the fork, fresh `nix develop -c just gate`
   and `just perturb`. Record counts. Known noise (SL-017 notes): ISS-008
   (cold-cache lint: run twice), the `#:TEST-EXIT-RULE` warning after the
   test summary, occasional "Headless river did not start" (rerun once).
5. **Env**: `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` and
   `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` unset (spawns background;
   Sonnet/Opus available). Permission mode: log it.
6. **Other writers**: SL-017's seat and its charters in the main copy;
   uncommitted foreign `.doctrine/` records (decisions 205..216, backlog
   024/025/099, observations) and `flake.nix`, `t/fixtures/ids.lisp`,
   `t/restore.lisp`. Never touch or commit them. In the main copy, commit
   only SL-018's own doctrine paths.
7. Write notes § Implementation run (main copy); commit it before C1.

## Standing facts for every charter

- **Where**: source work in the fork only; doctrine state through the CLI
  in the main copy (`doctrine slice phase 18 PHASE-NN --status …`,
  `doctrine slice verify-vt 18` — run it in the fork if it reads source,
  else after landing; the sub-orchestrator checks which and logs it).
- **Host gate** per phase, in the fork, fresh `nix develop -c just gate`
  and `just perturb`; `just integration` at PHASE-04 (EX-2).
- **pi's jail**: `just test`, `just lint`; no jj, nix, direnv; private
  `/tmp`; hand files over inside the fork.
- **Layering (ADR-003)**: PHASE-01's functions are pure, in `src/model/`,
  import nothing above `orrery.model` (`scripts/layers.lisp` enforces it).
- **User values (STD-001/002/003)**: tests as tree literals; any placement
  test sets its own policy and reads no shipped default; one helper per idea
  in `t/fixtures/`.
- **Cite file and function, never a line number**, in sheets and briefs.
- **Ledger**: at each `/phase-plan`, run the staleness check and copy the
  phase's governing rows into the sheet. Realisation choices become
  variance rows with `phase = "PHASE-NN"`.
- **record-delta**: `doctrine slice record-delta 18 --commit <sha> --force`
  (the default range will sweep foreign commits).
- **Reviews**: RV-078 (design), RV-079, RV-080 (plan) concluded; do not
  reopen. **Codex: available, use judiciously** (user ruling, 2026-12-07).
  Planned use: one Codex review (strong tier) of PHASE-02, the slice's
  correctness core; Opus adjudicates only contested findings. Elsewhere pi
  `judgement` or the sub-orchestrator's read; a phase that fails twice may
  earn a Codex diagnosis. Before the first Codex call in a session, list
  models (`codex debug models | jq …`, per the user's global instructions)
  and report any tier superseded. Brief Codex to record on the ledger as it
  goes (memory: codex exits mid-turn).

## Per phase

Tier key: **pi** = quotient `implement` / `judgement`; **S** = Sonnet
(`capsule-worker` with model override); **O** = Opus. Each Claude spawn
logs its reason.

| phase | tests | code | review | main risk → mitigation and negative controls |
|---|---|---|---|---|
| 01 model | S: EX-5's list verbatim, as tree literals, in t/tree.lisp, t/focus-history.lisp, t/selection.lisp | pi: rename (mechanical, `\bremove-window\b`), `tree-insert` param + docstring, `recent-first`, `arrived-selection` (bodies verbatim in design § Model) | sub-orch read against VA-1 | **Characterisation tests that cannot go red.** EX-5's tree-insert/collapse cases describe behaviour `tree-insert` + `normalise` already have: they will pass on first run. Controls: make `normalise-child` keep a one-child transparent container → the collapse tests red; drop `reitem`'s mark clearing → the marks test red; let `arrived-selection` consider the root → sole-content test red. VA-1 grep: `\bremove-window\b` (not `tree-remove-windows`) |
| 02 move | S: EX-5's list in t/context.lisp; the structured two-context WM helper in t/fixtures/wm.lisp | pi: `edited-tree`, `store-edited-trees`, `expect-departure`, `forget-cell-windows`, `move-container-to-context` | **Codex review** (strong tier; reason: the step order that keeps every state between steps valid, and "nothing between the two stores can signal", are the slice's correctness core); O adjudicates contested findings | Premise drift from SL-017 PHASE-07 (EN-3: re-read every named function; a premise that no longer holds → `/consult`, an interrupt). Controls: store the trees in two `edit-tree` calls with a minting step between → VA-1 read fails; remember arrivals for every seat → second-seat test red; skip `expect-departure` → source-hint test red |
| 05 faults | S: two fault tests; `signalling-minter` in t/fixtures/ids.lisp (wraps `alphabet-minter`) | sub-orch: fixes only (no new src) | pi `judgement`: late-fault assertions match EX-1 | **A fault test that faults for the wrong reason.** The minter must signal on the call the test intends: assert the signal came from the intended step (e.g. condition slot or call count), not just that something signalled. Control: a counting minter outside the alphabet → round trip fails for the wrong reason (RV-080 F-1) — confirm the helper avoids it |
| 03 commands | S: EX-5's list in t/context.lisp with the test's own keymap | pi: `item-to-adjacent`, `move-item`, `carry-item`, `outline-arrived`; remove `carry-window`; rewire four commands; docstrings; README | pi `judgement` | Existing four-command tests must be untouched in the diff (VA-1, RV-079 F-5): check `git diff --stat` on them. Controls: root check outside `item-to-adjacent` → root-outlined test red; carry focusing before the move completes → second-carry test red |
| 04 headless | S: one case in t/context-headless.lisp (re-read after SL-017 PHASE-12) | — | sub-orch read | Integration is host-only: sub-orch runs it. SL-017 PHASE-12 edits the same file: re-fork after it lands if needed. VH-1 is the user's; leave open |

### Model steer for PHASE-01 (asked)

Small, pure, specified to the body: the design gives `recent-first` and
`arrived-selection` verbatim; the rest is a rename and a docstring. Its one
real risk is tests that pass without proving anything (above).

- **Tests: Sonnet.** Transcribing ~14 EX-5 cases into tree literals is
  close-adherence work, and STD-002 makes literal shape matter. pi tends to
  drift on exact case lists.
- **Code: pi `implement`.** Mechanical; one run, a request ceiling around 40.
- **Review: the sub-orchestrator's own read** of VA-1 plus the three
  negative controls. No Opus: nothing here needs judgement a control can't
  settle.
- **No sub-orchestrator for C1 (decided, user deferred to the seat,
  2026-12-07).** The run halts after PHASE-01 anyway (PHASE-02 waits on
  SL-017 PHASE-07), so C1 is a standalone session: the agent drives it
  directly via `/worktree` → `/phase-plan` → `/execute`, layered with
  `/pi-orchestrate` (Sonnet tests, pi code, own review). C2..C4 run later
  under `/super-orchestrator` with sub-orchestrators as sketched.

## Consult points and parking

- 01 parked → halt (everything needs it).
- SL-017 PHASE-07 not completed when C1 is landed → stop; the morning
  report says "waiting on SL-017 PHASE-07". Do not start 02 early.
- 02's EN-3 premise fails → `/consult`, park 02 → halt (05, 03, 04 need it).
- 05 parked → halt (03's EN-1 needs it).
- 03 parked → halt. 04 parked → hand to audit with 04 open.
- Any phase failing twice → interrupt.
- A merge conflict at landing beyond `src/packages.lisp` exports → user.

## Deferred, not run work

Reconcile owns the design's "For reconcile" list and the
`cell-holds-p` → `cell-holds-window-p` variance. Halt before `/audit SL-018`.
