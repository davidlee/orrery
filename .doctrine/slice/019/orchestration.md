# SL-019 orchestration sketch

The seat (`/super-orchestrator`) owns this file and updates it during the
run. It is a starting point, not a contract. Authority stays in `design.md`
(locked, run revision 68), `plan.toml` (six phases, execution order
01 → 02 → 03 → 06 → 04 → 05) and `commitment-ledger.toml`. Precedents:
SL-017's main-copy run (`.doctrine/slice/017/orchestration.md` and its
notes § Implementation run) for standing facts; SL-018's for the fork
alternative and its sharp edges. This sketch restates only what differs.

```
seat (super-orchestrator)                    workspace: .worktrees/sl-019 (jj workspace)
  ├── preflight  workspace · quotient probe there · baseline · slice started
  ├── C1  PHASE-01   rule-owned params (wide, mechanical)     S tests, pi code, pi review
  ├── C2  PHASE-02   column model: placement, edges           S tests, pi code, pi review + control
  ├── C3  PHASE-03   step and the hop; tree-move :replace     S tests, pi→S code, Codex review
  ├── C4  PHASE-06   entry, beside; generators widen          S tests+props, pi code, pi review + control
  └── C5  PHASE-04, 05  mirror, adjust-left-max; policy       S tests, pi code, pi review; slice evidence
        each Cn = a fresh sub-orchestrator (agent type `sub-orchestrator`)
        between charters: seat may follow the line (rebase); halt before /audit SL-019
        landing on the line: seat + user, after C5
```

**Supervision** (user ruling, 2026-12-08): unattended, for the most part:
the super-orchestrator envelope as written; interrupts by push
notification; the user is present for preflight and landing.

**Order: serial.** Each phase's EN-1 names its predecessor; all share
`src/packages.lisp`.

## Where: a jj workspace (user, 2026-12-08)

The main copy holds other sessions' uncommitted work: at sketch time
SL-017's audit fixes for RV-085 (F-4, interrupts during restore) in
`src/model/restart-state.lisp`, `src/packages.lisp`, `src/session/*.lisp`,
`src/wm/restore.lisp`, `t/restart-state.lisp`, `t/restore.lisp`,
`t/restart-headless.lisp` and `flake.nix`; RV-086 (SL-018 audit) and SL-020
(design) are also live. Gating in the main copy would test their half-built
work, and PHASE-01's EN-2 fails there. So SL-019 runs in its own workspace.

**A jj workspace, not a git worktree** (seat's choice, after SL-013 and
SL-018). SL-013 ran all six phases in `jj workspace add .worktrees/sl-013`
cleanly (mem.pattern.jj.slice-in-own-workspace). SL-018's git-worktree forks
hit both jj traps: a rebase moved a live fork's branch
(mem.pattern.jj.rebase-moves-worktree-bookmarks), and deleting a fork
branch abandons commits (mem.pattern.jj.git-branch-delete-hides-unpromoted).
A jj workspace has no branch to move or delete, and jj works in place.

- Setup: `jj workspace add .worktrees/sl-019 -r <base>`; copy the untracked
  `.envrc` in and `direnv allow`; check `direnv exec .worktrees/sl-019 env
  | grep CL_SOURCE` names the workspace, not the root
  (mem.pattern.jj.gate-in-workspace). `.worktrees/` is gitignored and under
  the quotient root, so pi runs there with `cwd` = the workspace.
- **Base** (user ruling, 2026-12-08): the line's tip **after RV-085's
  fixes are committed** (they were nearly done at sketch time). PHASE-01
  rewrites the same codec (`encode-params`, `params-problem`,
  `+restart-state-format+`), so this avoids the one foreseeable semantic
  merge. Preflight checks `jj st` in the main copy: if
  `src/model/restart-state.lisp` or `t/restart-state.lisp` is still
  uncommitted there, do not fork; ask the user, or (if they are away) stop
  with a one-line push.
- **Source and tests**: edited and committed in the workspace only, with
  `jj commit <paths> -m …` run there.
- **Doctrine state**: slice-019 files may be committed in either place, but
  verbs resolve oddly from a workspace (`record-delta` wrote to the default
  workspace's state in SL-013). Rule: run doctrine verbs **in the main copy**
  (status flips, notes, plan edits, record-delta), except `doctrine slice
  verify-vt 19` and `doctrine slice phases 19`, which read source/sheets: run
  those in the workspace with `-p .` where the verb takes it. The first
  charter confirms each and logs it.
- **Following the line** (seat only, between charters, optional): `jj rebase
  -b sl-019@ -d default@-` after checking `default@-` is a finished commit.
  Re-gate in the workspace after every rebase; shas change, so record-delta
  uses `--commit <sha> --force`. List-union conflicts (exports, asd
  components, fixtures, suites) are in-envelope; a semantic conflict (the
  restart codec, a shared struct or constructor) is an **interrupt**.
- **Landing** (seat + user, after C5, before audit): rebase onto the line's
  last commit, gate there, then `jj bookmark set main` and `just promote
  main` (bare `just promote` takes the default workspace's `@-`). Never
  `jj workspace forget` before the slice's commits are reachable from main.

Other writers in the main copy are then no conflict at all. Another writer
in the **workspace** would be (none expected): interrupt.

## Preflight (seat, human present)

1. **Plan ready (blocks).** Slice `ready`, design locked, six phases
   materialised. Phase sheets are unexpanded: each charter runs
   `/phase-plan` first. Flip the slice to `started` before C1.
2. **Workspace** as above. Record base sha and the main copy's foreign
   files.
3. **quotient.** SL-017 probed the jail and needed no form change. Re-probe
   only that the workspace `cwd` is accepted, the write form's `just test`
   count equals the host's in the workspace, and `just lint` is 0 warnings
   (the jail lacks jj and nix; if `just lint` needs them, workers lint with
   `scripts/lint.lisp` directly). Integration, style-independence and
   perturb stay host-only. Never run a host gate and a jail compile at once
   in the same tree (shared `~/.cache/common-lisp`).
4. **Baseline** on the host, in the workspace, fresh `nix develop -c just
   gate` and `nix develop -c just perturb`. Record counts. Known noise:
   ISS-008 (lint on a cold cache: run twice), the `#:TEST-EXIT-RULE` warning
   after the summary, occasional "Headless river did not start" (rerun
   once); the unit suite is a little over its 5 s budget (CHR-027,
   advisory).
5. **Env.** `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` and
   `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` unset at sketch time: spawns run in
   the background; Sonnet/Opus available to sub-orchestrators. Log the
   permission mode.
6. **Codex** (user ruling, 2026-12-08): available, sparingly: **one
   review, at most two** for the whole run. Planned: C3 (PHASE-03). The
   second is held in reserve for, in order: a phase that fails twice and
   needs a diagnosis; else PHASE-06's property oracles if pi's review
   leaves doubt. The seat spends it, not a sub-orchestrator on its own.
   Before the first call list models per the user's global instructions and
   report any superseded tier. Brief Codex to record findings on the ledger
   as it goes (memory: Codex exits mid-turn).
7. Write notes § Implementation run (main copy); commit it with this file
   before C1.

## Standing facts for every charter

- **jj, not git.** `jj commit <paths> -m …`, explicit paths only, run in
  the workspace for code. Never `git stash`/`git checkout`. Code and
  `.doctrine/` in separate commits.
- **Host gate** per phase from the workspace root, fresh `nix develop -c just
  gate` and `nix develop -c just perturb`. No integration run is needed: the
  slice adds no headless case and touches no protocol code (PHASE-05 EX-4);
  run `just integration` only if a phase touches a `t/*-headless.lisp` file.
- **pi's jail**: `just test`, `just lint`; no jj, nix, direnv; private
  `/tmp`; hand files over inside the repo.
- **Layering (ADR-003)**: all new functions are pure, in `src/model/`,
  except the two commands and the keymap (`src/commands/commands.lisp`) and
  one docstring in `src/wm/cell.lisp`.
- **User values (STD-001/002/003)**: tests as tree literals via the columns
  fixture (PHASE-02 EX-4); edge tests bind the floor with
  `with-minimum-share`; command tests bind their own keys; any placement
  test sets its own policy. One helper per idea in `t/fixtures/`.
- **Cite file and function, never a line number**, in sheets and briefs.
- **Ledger**: at each `/phase-plan`, run the staleness check and copy the
  phase's governing rows into the sheet; realisation choices become variance
  rows with `phase = "PHASE-NN"`.
- **verify-vt**: `doctrine slice verify-vt 19` after each phase. A VT whose
  `keywords` don't match what the tests call is fixed in `plan.toml`
  (in-envelope; SL-018 PHASE-03 needed this).
- **record-delta**: `doctrine slice record-delta 19 PHASE-NN --commit <sha> --force`
  — run it **after** flipping the phase `completed`: the flip rebinds the
  phase's boundary to the main copy's range and overwrites an earlier
  record-delta (C3 finding; PHASE-02's row went wrong this way).
- **verify-vt in the workspace reads the workspace's `plan.toml`**, which is
  the base's: VT keyword fixes committed in the main copy are invisible
  there (PHASE-02 VT-2 shows FAIL in the workspace for this reason only).
  Judge only the current phase's VTs; landing resolves the rest.
- **Perturb flake ISS-023** (cursor-theme, `DELETE-FILE-ERROR` on
  `state.tmp`): rerun once; capture the failing log.
  (the default range sweeps other sessions' commits).
- **pi in the workspace** cannot run jj (no jj in the jail); the
  sub-orchestrator runs diffs and commits itself.
- **Reviews**: RV-081 (design) concluded; do not reopen. Plan review
  findings are folded into `plan.toml`.
- **Log**: envelope decisions go to notes § Autonomy log, one line each.

## Per phase

Tier key: **pi** = quotient `implement` / `judgement`; **S** = Sonnet
(`capsule-worker`, model override); **O** = Opus. Each Claude spawn logs its
reason.

| phase | tests | code | review | main risk → mitigation and negative controls |
|---|---|---|---|---|
| **01** params (C1, alone: widest edit) | S: EX-7's eight rows + EX-1's constructor errors, in t/tree.lisp, t/restart-state.lisp, t/commands.lisp | pi: accessors (`rule-params-key`, `rule-params`, `container-with-rule-params`), readers in plan.lisp / resize.lisp, `tree-set-param`, codec bump and per-entry filter. pi (second run): migrate every flat `:params` in t/ (EX-5's file list) — the constructor's type check makes the suite itself the checklist | pi `judgement` on VA-1's grep; sub-orch reads the codec diff | **Silent behaviour change** where a phase promises none. The suite is the guard: the existing count must hold, with only EX-5's edits to existing tests. Controls: `rule-params` answers the whole params (no isolation) → the IMP-023 test goes red; `tree-form` prints the flat plist → `tree-form-inverts-tree-of` red; skip the format bump → old-format test red. If the base predates RV-085's fix, the codec is the landing seam: log it for the seat |
| **02** columns (C2, alone: 13 test rows, rounding) | S: EX-5's thirteen rows with the two worked rounding figures verbatim; the columns fixture (EX-4) first, since every later phase uses it | pi: `left-count`, `master-columns`, placement via `split-weighted`, `master-stack-move-edge`, `move-divider`'s clamp, `move-stack-edge` (formulas in design § The column model); S on a second failure | pi `judgement` against the design's tables; sub-orch runs VA-1 | **Rounding**: the worked figures (26/50/25; 50/168/52 at origin 67½) are the oracle; pi must not "fix" a figure to match its code — a mismatch goes to the sub-orch. **Floor oracle**: VA-1's control (old predicate passes a shrink from the floor, new fails). **Default unchanged**: `:left-max` absent or 0 must equal today's placement and edges; existing rules/plan tests stay unedited (check `jj diff --stat`) |
| **03** step, hop (C3, alone: correctness core) | S: EX-6's rows incl. the two worked hops, and `same-set-p` cases | pi: `same-set-p`; `master-stack-step` from § Handlers' Step table; `tree-move`'s `(:replace …)` branch. **S** if pi's first run fails any table row (the table has ~10 branches and two inputs pi tends to drop: entry policy, visible count) | **Codex** (strong tier; reason: the hop changes `:left-max` and rebuilds the parent outside the existing answer kinds; `tree-move` is shared by every directional command). O adjudicates contested findings | Hop invariants: never empties or creates a column; the same move undoes it; identity kept. Controls: hop from the stored k instead of the visible count → "a hop steps from the visible count" red; drop the `same-set-p` guard → the lost-child error test red. VA-3 grep: `:replace` produced only by `master-stack-step`, consumed only by `tree-move` |
| **06** entry, generators (C4, alone: property work) | S: EX-3's rows and the three changed expectations (only those three; `jj diff` on t/direction.lisp shows no other edited expectation). S also writes EX-4's properties (reason: oracle precision; RV-081 F-1 was a vacuous generator) | pi: `column-top`, `master-stack-entry`, `master-stack-beside`; retire `master-and-stack` | pi `judgement` on the property oracles vs EX-4; sub-orch runs VA-1 and VA-2 | **Vacuous properties.** Reach counts must fail at zero; VA-1's control (generator wraps its plist under the rule key → centred count zero → property fails). Property runtime: if `just test` grows past its budget, lower trial counts, not the reach checks; log it. The one user-visible change (`:left` lands at the top) is design-settled — not a finding |
| **04** mirror, adjust (C5) | S: EX-6's mirror and command rows; EX-7's property additions | pi: mirror trait, `master-stack-mirror`, `left-max-adjusted`, `edit-through-selection` predicate, commands, shape-mode keys | pi `judgement`; sub-orch runs VA-1 grep | Keymap: existing Super+period/comma untouched (VA-1). Control: `left-max-adjusted` from stored k, not visible → stale-cap test red; mirror twice not identity → property red |
| **05** policy (C5) | S: EX-2's rows incl. the codec round trip | pi: type, `policy-position`, `tree-insert`'s `(:first-in OTHER)`, docstring | sub-orch read; sub-orch writes EX-4's slice evidence to notes | Tests must set their own policy (STD-001; memory: tests independent of default config). Control: `policy-position` ignores the hint → "a hint still wins" red. EX-4's `jj diff` over the slice's commits: nothing under src/river/, src/session/, src/wm/ but the cell.lisp docstring |

Tests are red before code in every phase; the sub-orchestrator records the
red count and its reasons (undefined names, or the named changed
expectations) before code starts.

## Consult points and parking

- EN-2 in the workspace: its `jj st` must be clean of foreign edits (the
  main copy's are irrelevant). A foreign edit there → interrupt.
- An EN-2 premise re-read no longer holds (e.g. RV-085's fix changed
  `params-problem`'s contract) → `/consult`; park → halt.
- Any phase failing after two sub-orchestrator attempts → interrupt.
- A worked figure or table row in the design that is arithmetically wrong →
  in-envelope correction, flagged for audit (Autonomy log); a row that is
  *behaviourally* wrong → interrupt.
- 04 parked → 05 may still run (no code dependency; only file sharing).
  Every other park halts the run.

## Deferred, not run work

Reconcile owns design § For reconcile. Halt before `/audit SL-019`.
