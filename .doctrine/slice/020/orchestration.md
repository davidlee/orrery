# SL-020 orchestration sketch

The seat (`/super-orchestrator`) owns this file and updates it during the
run. It is a starting point, not a contract. Authority stays in `design.md`
(locked), `plan.toml` (three phases, serial 01 → 02 → 03) and
`commitment-ledger.toml` (101 rows). The standing precedent is SL-019's run
(`.doctrine/slice/019/orchestration.md` and its notes § Implementation run).
This sketch restates only what SL-020 needs or does differently.

```
seat (super-orchestrator)                   workspace: .worktrees/sl-020 (jj)
  ├── preflight  workspace · quotient probe there · baseline · slice started
  ├── C1  PHASE-01  run-h rule + root-only guard     S tests, pi code, pi review
  │               VH-1 owed to the user (not blocking; user ruling)
  ├── C2  PHASE-02  camera in the model + property   S tests+property, pi code,
  │               Codex review (the one planned), F-4 controls
  └── C3  PHASE-03  camera through cell/WM/drag      pi tests+code, pi review
        each Cn = a fresh sub-orchestrator (agent type `sub-orchestrator`)
        halt before /audit SL-020; the user runs both VH checks first
```

## User rulings (2026-12-08)

- **Plan agreed** ("plan agreed").
- **Unattended**, under the super-orchestrator envelope as written;
  interrupts go out as push notifications.
- **River checks at the end.** PHASE-01's VH-1 (EX-8) does not block the
  run. C1 completes the phase's code and gates, records EX-8 as owed in
  notes § Implementation run, and flips the phase `completed` with that
  note. The user runs PHASE-01/VH-1 and PHASE-03/VH-1 together before
  audit. If PHASE-01/VH-1 then fails, that is a `/consult` over the whole
  slice, not a per-phase repair.
- **Codex: one review, one in reserve.** Planned: PHASE-02, strong tier
  (`gpt-6.2-sol`). The seat spends the reserve, and only on a phase that
  failed twice. Models listed 2026-12-08: tiers current. Brief Codex to
  record findings on the ledger as it goes (memory: Codex exits mid-turn).

## Where: a jj workspace

The same arrangement as SL-019 (mem.pattern.jj.slice-in-own-workspace;
mem.pattern.jj.gate-in-workspace). Only differences are listed.

- Setup: `jj workspace add .worktrees/sl-020 -r <base>`, copy `.envrc`,
  `direnv allow`, check `CL_SOURCE_REGISTRY` names the workspace.
- **Base:** the main line's tip (`default@-`) when preflight runs, which
  holds the SL-020 plan. No pending fix needs to land first.
- **Main copy is not ours.** At sketch time it holds `flake.nix`
  (uncommitted, another session) and other sessions' `.doctrine/` files.
  Never commit, revert or gate them.
- **Doctrine verbs** in the main copy, except `doctrine slice verify-vt 20
  -p .` and `doctrine slice phases 20 -p .` (workspace). `record-delta 20
  PHASE-NN --commit <sha> --force` runs **after** the `completed` flip
  (SL-019 C3 finding). Workspace `verify-vt` reads the base's `plan.toml`:
  judge only the current phase's VTs.

### SL-019 runs alongside

SL-019 is mid-run in `.worktrees/sl-019` (PHASE-03 at sketch time) and
touches the same files: `src/model/rule.lisp` (`rule-traits`),
`src/model/builtin-rules.lisp`, `src/model/resize.lisp`,
`src/packages.lisp`, `t/properties.lisp` (`random-params`), `t/rules.lisp`,
`t/layers.lisp` (`*facade-exports*`). It also changed how a container's
params are stored (`rule-params`, DEC-206).

- **Whichever lands second merges** (DEC-221): the two `rule-traits` slots
  (`root-only-p` here; SL-019's own), and the camera step's `:margin` read
  (`container-params` here, `rule-params` after SL-019). PHASE-02/EX-3
  already says "the root's params accessor current on this line".
- **Following the line** (seat only, between charters, optional): if
  SL-019 lands on main mid-run, rebase `sl-020@` onto it before the next
  charter (`jj rebase -b sl-020@ -d default@-`), re-gate, and charter the
  merge as that charter's first task. List-union conflicts (exports, asd
  components, `*facade-exports*`, suites) are in-envelope. A conflict in
  `rule-traits`, `random-params` or the params read is in-envelope
  **only** as DEC-221 describes. Anything else is an interrupt.
- **Landing** (seat and user, after C3 and the VH checks, before audit): as
  SL-019's, rebase onto the line's last commit, gate, `jj bookmark set
  main`, `just promote main`. Never `jj workspace forget` before the
  slice's commits are reachable from main.

## Preflight (seat)

1. Plan ready (blocks): slice `ready`, three phases materialised, sheets
   unexpanded (each charter runs `/phase-plan` first). Flip the slice to
   `started` before C1.
2. Workspace as above; record base sha.
3. quotient: re-probe that the workspace `cwd` is accepted and the write
   form's `just test` count and `just lint` warnings equal the host's
   (SL-019's probe found no form gap). Never run a host gate and a jail
   compile at once in one tree (shared `~/.cache/common-lisp`).
4. Baseline on the host in the workspace: fresh `nix develop -c just gate`
   and `nix develop -c just perturb`. Known noise: ISS-008 (lint on a cold
   cache: run twice), ISS-023 (perturb `DELETE-FILE-ERROR` on `state.tmp`:
   rerun once, keep the log), "Headless river did not start" (rerun once).
5. Env: `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` and
   `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` unset at sketch time (spawns run
   in the background; Sonnet/Opus available). Log the permission mode.
6. Write notes § Implementation run (main copy) and commit it with this
   file before C1.

## Standing facts for every charter

- jj, not git; explicit paths; code and `.doctrine/` in separate commits;
  code committed in the workspace. Never `git stash` or `git checkout`.
- Host gate per phase from the workspace root: fresh `nix develop -c just
  gate` and `nix develop -c just perturb`. **Integration** (`just
  integration`): PHASE-03 runs it once. It changes `replan`, `plan-inputs`
  and `evaluate-cell`, which every headless case reaches. Neither earlier
  phase needs it.
- pi's jail: `just test`, `just lint`; no jj, nix or direnv; private `/tmp`.
  The sub-orchestrator runs diffs and commits.
- Layering (ADR-003): the rule, the camera and `show-camera` are pure
  model code; the WM gains one cell slot and one plan input; commands gain
  one predicate.
- Tests (STD-001/002/003; memory: tests independent of default config):
  every test passes the `:width`, `:margin`, `*rules*` and new-window
  policy it relies on. No test pins the shipped 1/2 or 32 (ledger C-12 and
  C-13 accept this). One helper per idea in `t/fixtures/`.
- `run-h` never joins `*rules*` or `*built-in-rules*` (PHASE-01/VA-1).
- Cite file and function, never a line number, in sheets and briefs.
- Commitment ledger: at each `/phase-plan`, run the staleness check and
  copy the phase's governing rows into the sheet. Realisation choices
  become variance rows (`phase = "PHASE-NN"`). Two plan-time variances
  already exist (C-63 `replan` callers, C-40 `cell-camera`).
- Reviews: RV-087 (design), RV-088 and RV-089 (plan) are concluded. Do not
  reopen them.
- Log: envelope decisions go to notes § Autonomy log, one line each.

## Per phase

Tier key: **pi** = quotient `implement` / `judgement`; **S** = Sonnet
(`capsule-worker`, model override); **O** = Opus. Each Claude spawn logs
its reason.

| phase | tests | code | review | main risk → mitigation and controls |
|---|---|---|---|---|
| **01** rule + guard (C1) | S: EX-6's rows in t/rules.lisp, t/direction.lisp, t/commands.lisp, t/cell.lisp, plus VT-4's `*facade-exports*` (reason: the root-only cases bind `*rules*` precisely; a loose test passes vacuously) | pi: `root-only-p` slot, `run-width`, `run-margin`, `run-h`, traits, `run-move-edge`, `root-only-refused-p`, `next-rule`'s `root-p`, `set-rule`, `cycle-rule`, `group`, exports and REPL docstring | pi `judgement` against § The run-h rule and § The root-only refusal; sub-orch runs VA-1 | **Root read inside the edit.** The design reads the root once, before the edit (`eq` against the cell's stored tree). Control: compare against the edited tree instead → "set-rule 'run-h below the root" goes red. **Cycling stalls.** Control: `next-rule` ignores `root-p` → "steps past it and keeps cycling" goes red. **`group` warns needlessly.** It asks only once it has a partner (RV-089 F-4). EX-8 (VH-1) is recorded as owed, not run |
| **02** camera in the model (C2) | S: t/camera.lisp (six rows and the half-pixel integer row), t/plan.lisp's three rows and the tab-hidden row, t/neighbour.lisp's row, the `:root-rule` hook and the property in t/properties.lisp (reason: oracle precision; RV-087 F-4 is about a property that passes vacuously) | pi: camera.lisp, asd entries, `placement-with`, `container-entry-with`, the plan's camera slot and header, `show-camera`, exports | **Codex** (strong tier; reason: `camera-following`'s cases and capped margin, and whether the property's oracle is sound). O adjudicates contested findings | **Vacuous property (RV-087 F-4).** EX-7's two controls are run by hand and recorded in notes: a `show-camera` that never moves fails clause 1; the margin-triggered rule fails clause 2. Also check the property reaches the "moved" branch: count trials where the camera changes, and fail at zero. **Integer drift.** The camera must stay an integer (`sendable-rect`); the half-pixel row guards it. **Unshown plan equality.** Compare entries; only the camera slot differs (RV-089 F-3) |
| **03** camera in the WM (C3) | pi: EX-4's rows (t/plan.lisp, t/cell.lisp); mechanical caller updates across t/ (EX-1, EX-2) | pi: `plan-current-p`, `drag-live-p`, `drag-live-in-p`, `drag-start-site`, the cell slot and reader, `evaluate-cell`, `replan`, `plan-inputs`, the `cell-camera` export (orrery.wm only); S if pi fails twice | pi `judgement` against § Who holds the camera | **Wide signature churn.** The compiler lists every caller, so the suite is the checklist; EN-2 names the two easy-to-miss callers (`outline-wm`, t/chrome-applier.lisp). **Camera lost on failure.** Control: `replan` stores the plan's camera unconditionally → "a failed evaluation … leaves the strip where it was" goes red. **Stale drag.** Control: `plan-current-p` ignores the camera → its row goes red. **Facade.** `cell-camera` must not enter the facade (`facade-exports-public-api` is exact). Runs `just integration` once |

In every phase, tests go red before code. The sub-orchestrator records the
red count and why (undefined names, or a named changed expectation) before
code starts.

## Consult points and parking

- EN-2 in the workspace: its `jj st` must be clean of foreign edits. A
  foreign edit there → interrupt.
- An EN-2 premise no longer holds (e.g. SL-019 landed and changed
  `rule-traits` or the params accessors beyond DEC-221's merge) →
  `/consult`; if parked → halt.
- A phase failing after two sub-orchestrator attempts → seat may spend the
  Codex reserve on a diagnosis; else interrupt.
- A design table row or worked example that is arithmetically wrong →
  in-envelope correction, flagged for audit. One that is behaviourally
  wrong → interrupt.
- Phases are strictly serial: any park halts the run.

## After C3 (seat, user present)

1. The user runs PHASE-01/VH-1 and PHASE-03/VH-1 on river. Record each
   result in notes and mark the matching exit criterion (P1/EX-8,
   P3/EX-6).
2. Landing as above.
3. Halt. Do not begin `/audit SL-020`.
