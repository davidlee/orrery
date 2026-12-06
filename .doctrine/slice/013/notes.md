# Notes SL-013: Fullscreen and maximised: remembered per-window marks, shown while focused

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-06 · plan (design locked, run revision 65) · c32122bd

### Produced

- design.md (nine sections), locked at run revision 65
- DEC-135 to DEC-138, DEC-140 to DEC-157 (DEC-139 superseded by DEC-141;
  DEC-157 amends DEC-142/143/148/150: two-dimension marks)
- RV-054: first design review pass, concluded; F-1 to F-17 verified
- RV-055: fresh-eyes review by two pi threads (Codex out of credits);
  F-1 to F-23 verified; the lock's disposition is `waived`, citing RV-055,
  because RV-054 was stale
- IMP-075: plans are evaluated from the primary seat only
- commits: c32122bd (RV-055, DEC-157, design revision); the lock, the move
  to plan and this harvest are committed together after it

### Learned

- RV-054 F-6 and F-1: research rows R-2 and R-1 were wrong or incomplete.
- River facts the design rests on, read in ~/.local/src/river and not visible
  to a pi sandbox: WindowManager.zig:561 (fullscreen only while not hidden);
  Window.zig:831 (manage state applied whole); Window.zig:974 (fullscreen
  decorations clipped); Window.zig:581-601 with :80-94 (a window's requested
  state resets when the WM goes away).
- mem.fact.doctrine.design-apply-acceptance-records-design-accepted — a
  top-level acceptance in design apply records design-accepted.

### Open

- Design open points (design.md, last section): no fullscreen special case in
  arrange and render; the ring skip that river's clip makes redundant.
- Ordering with SL-012: whichever lands second moves pointer hit-testing to
  cell-plan.
- RV-055 F-14: a live REPL flip of *client-maximize* leaves a set flag; stated
  as a known limit, not changed (it would reverse a DEC-150 consequence).

## Implementation run

Seat: /super-orchestrator (Opus 5.5), started 2026-12-06. Five charters (C1 01 · C2 02 · C3 03 · C4 04 · C5 05+06); halt before audit. Charter plan and standing facts: `orchestration.md`.

User rulings (2026-12-06, tier 1, in the seat's launch prompt): run in the jj workspace `.worktrees/sl-013`, never the default workspace; five charters; Opus reviews PHASE-03 only plus any seam conflict at a rebase; SL-012's swap edit is `tree-swap-items`; RV-054..RV-057 are concluded, do not reopen; commit only by explicit path; never `git stash`/`git checkout`; never move `main`/`stable`; halt before `/audit` (PHASE-05 VH-1 is the user's live check).

Preflight:
- Workspace `sl-013` at `.worktrees/sl-013`, based on `530431c2` (`default@-` at preflight; contains the SL-013 sketch commit 516f73db, SL-011's halt and SL-012 PHASE-01). Basing on `default@-` is the orchestration sketch's preflight rebase, done at creation.
- `.envrc` is ignored (not tracked), so a new jj workspace has none and direnv falls back to the repo root's (`CL_SOURCE_REGISTRY` named the root). The seat copied the root's `.envrc` into the workspace and re-allowed it; `direnv exec .worktrees/sl-013 env` now names the workspace. Worth a backlog note for future workspaces.
- Doctrine state materialised in the workspace (`doctrine slice phases 13`); slice `ready → started` there.
- Host gate command: from the workspace root, `direnv exec . just <recipe>` (test, lint, integration, style-independence).
- Host baseline (workspace, cold cache): `just test` 4392 pass / 0 fail; `just lint` 0 warnings on both runs (ISS-008 did not fire); `just integration` 798 / 0; `just style-independence` pass. SL-012's seat was running its own gates in the default workspace at the same time.
- **Reading test output.** `just test`'s tail ends with "caught 1 fatal ERROR condition" and an undefined `#:TEST-EXIT-RULE`: a test that compiles a deliberate bad `defkeymap`, printed *after* the summary. It is not a failure. Read the summary: `grep -E 'Did [0-9]+ checks|Pass:|Fail:'`. A pi worker misread it at the probe; every brief must give the grep.
- pi jail (quotient forms, probed with cwd = the workspace; no form change needed): read form has sbcl, just, river, foot, rg, network; root read-only; no jj, nix, wayland-scanner. Write form edits workspace files. Write form `just test` 4392 / 0, same as the host. **`just lint` fails in the jail** (exit 127, no `nix` for its `nix build .#orrery-cli` line). Workers lint with the Lisp half only: `CL_SOURCE_REGISTRY="$PWD/:$PWD/vendor//" sbcl --noinform --non-interactive --eval '(require :asdf)' --load scripts/lint.lisp`. Its verdict is the last line, `lint: N warnings`. In the jail its first run hit ISS-008 (4 deferred DESTROY-PROXY warnings from the vendored wayland client, exit 1); the second run gave 0 warnings. Run it twice before diagnosing. `integration`, `style-independence` and headless tests are host-only. Never run a host gate and a jail compile in this workspace at the same time.
- Env: `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` unset (spawns run in the background; the parent is woken by a notification); `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` unset (Sonnet/Opus available); permission mode auto.
- SL-012 at preflight (`default@-` = 530431c2): PHASE-01 completed (ed376c41, 5f2645f2); seat running C2 (PHASE-02, PHASE-03). Its PHASE-04 (`area`/`history` on `plan`, `content` on `container-entry`, `plan-current-p`, `hit-tile`) and PHASE-07 (`tree-swap-items`) have **not** landed. DEC-124 (e0843dc0) already renames the swap to `tree-swap-items` over any item, so the name is settled. The pre-C3 and pre-C5 rebases pick up whatever lands.
- Other writers: none in this workspace. `jj st` here at preflight showed only the slice-status change. The default workspace's dirty files are not on this line.

## Autonomy log

