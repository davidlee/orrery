# Notes SL-018: Move a container, with every window in it, to another context

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-07 · ready (plan reviewed; PHASE-01 next) · 81b15f29

### Produced
- Design locked, run revision 47; RV-078 concluded, severe findings routed (5bed4a0c)
- Plan: PHASE-01, 02, 05, 03, 04 in that order; commitment ledger 169 rows (2891f083..81b15f29)
- RV-079 (commitments), RV-080 (sequencing) — plan reviews, concluded
- Phase tracking materialised; slice status ready
- `.doctrine` changes committed promptly, separately; no code yet; gate not run (nothing to run)

### Learned
- mem.pattern.doctrine.route-severe-findings-before-verify — route blocker/major findings at dispose time or the design lock refuses
- planning re-grep: `cell-holds-p` in design.md is `cell-holds-window-p` (variances C-063, C-123 in commitment-ledger.toml)

### Open
- PHASE-02 gated on SL-017 PHASE-07 (variance on C-016); slices serialise on shared files
- design.md § Code impact "For reconcile" list (REQ-014, DEC-084, DEC-073/158, DEC-214, DEC-096/153, SPEC-002) — owed at /reconcile

## Implementation run

Plan: `orchestration.md`. PHASE-01 driven directly by the seat (Opus 5.5), no
sub-orchestrator (user deferred to the seat, 2026-12-07). Rulings (user,
2026-12-07): the user says when SL-017 PHASE-07 is done, then the seat merges
`sl-018` onto the working line and starts PHASE-02; Codex available, used
judiciously (planned: PHASE-02 review).

Preflight:
- Fork: `.worktrees/sl-018`, branch `sl-018`, base `0d95e7ed` (git worktree
  via `doctrine worktree fork`; inside the quotient root). Never gc it, delete
  its branch, or remove the worktree during the run
  (mem.pattern.jj.git-branch-delete-hides-unpromoted).
- Commit-before-spawn guard: the main copy is dirty with other sessions'
  files only (SL-017 src/ edits; foreign .doctrine records); the fork is at an
  explicit committed base, so nothing of ours is absent. Proceeded.
- EN-2: SL-017 holds an uncommitted `src/packages.lisp` in the main copy; the
  fork isolates PHASE-01 from it; merge point at landing.
- Host gate: in the fork, `nix develop -c just gate` and `just perturb`.
- Conformance boundary: status flips run in the main copy, so their HEAD is
  not the fork's; record the phase delta with `record-delta --commit <fork
  sha> --force`.
- Research advisory: drift only in the slice's own scope/design/plan files
  (added after the research stamp); no source drift; not refreshed.


### PHASE-01 (seat, 2026-12-07) — completed, code b92b5aaa on branch `sl-018`

- Baseline in the fork (fresh `nix develop`): `just gate` 7623 / 0, lint 0
  warnings; `just perturb` exit 0, 19 rows pass.
- Tests (Sonnet `capsule-worker`; reason: verbatim transcription of EX-5's
  case list into tree literals): 17 tests in t/tree.lisp, t/focus-history.lisp,
  t/selection.lisp; rename test follows `orrery.model::remove-item`. Red: 10
  failing checks, all undefined `remove-item` / `recent-first` /
  `arrived-selection`. Cases 1-8 passed at once (existing behaviour), as
  expected.
- Code (pi `implement`, one run, 11 requests, ~$0.01): rename, `tree-insert`
  parameter and docstring, `recent-first`, `arrived-selection`, exports.
- Negative controls (each restored byte-identical): (A) `collapsible-p` never
  true → 61 failed; (B) collapse drops the survivor's marks → 8 failed, incl.
  `a-transparent-container-holding-one-window-arrives-as-that-window`; (C)
  `arrived-selection` without `butlast` → 1 failed,
  `arrived-selection-stands-for-the-container-that-is-the-roots-only-child`.
- Gate (fork, fresh `nix develop`): `just gate` 7659 / 0, lint 0 warnings;
  `just perturb` exit 0, 19 rows pass. VA-1 (seat read): `rg -w remove-window
  src t` empty; `tree-insert` is `(tree item tree-position)`, check-type
  `tree-window`, docstring "a window or a container"; both new functions pure,
  in `orrery.model`, no WM reads. `doctrine slice verify-vt 18` (run in the
  fork): PHASE-01 VT-1..VT-3 PASS.
- record-delta `--commit b92b5aaa --force` (the completed flip ran in the
  main copy and recorded its HEAD).
- Not landed: stays on `sl-018` until the user says SL-017 PHASE-07 is done.

### Landing PHASE-01; PHASE-02 setup (seat, 2026-12-07)

- User: SL-017 PHASE-07 done (code 388d250f; SL-017 also at PHASE-08
  e28129f5). PHASE-01 rebased onto the line tip `9198b23c` with no conflict:
  now `00eff0a1` (bookmark `sl-018`); record-delta re-pointed. Undo point:
  `jj op restore a6b4fd513c53`.
- User ruling (2026-12-07): do NOT rebase SL-017's live `@` onto it now; that
  waits until SL-017 is between phases or done. Until then the SL-018 chain
  is a side head over the line; each phase's fork bases on its tip.
- PHASE-02 fork: `.worktrees/sl-018-b`, branch `sl-018-b`, base `00eff0a1`.
  Combined baseline there: `just gate` 7924 / 0, lint 0; `just perturb` 19
  pass. The old fork `.worktrees/sl-018` is spent: its branch moved with the
  rebase, so its checkout looks dirty. Leave it; never gc or delete it.
- Codex models listed: tiers current (strong gpt-6.2-sol).

### PHASE-01 landed on the line (seat, 2026-12-07)

- User: good time to rebase (SL-017 paused after PHASE-09). `jj rebase -r
  vumkwlku -A upknzxny`: PHASE-01 now `d3ba3e30`, directly under SL-017's
  `@`; no conflict; `rg -w remove-window src t` empty. Main copy `just gate`
  8114 / 0, lint 0. record-delta re-pointed to `d3ba3e30`. Undo point:
  `jj op restore a3103df2f507`.
- **Sharp edge:** the rebase also moved bookmark `sl-018-b` (it pointed at
  the rewritten commit), i.e. the git branch checked out in the live PHASE-02
  fork, so the fork's HEAD briefly carried SL-017 PHASE-09 changes its files
  lacked (a path commit there would have reverted them). Restored at once:
  `jj bookmark set sl-018-b -r 00eff0a1 --allow-backwards`. Change vumkwlku
  is now divergent (00eff0a1 at the fork base, d3ba3e30 on the line) until
  PHASE-02 is rebased onto d3ba3e30 at landing. Lesson: before a jj rebase,
  list bookmarks on the rewritten commits; a bookmark that is a live
  worktree's branch must not move.

## Autonomy log

- PHASE-01 · decided · control B changed from "reitem keeps marks for
  containers" to "collapse drops the survivor's marks": an inserted
  container's child is built fresh by `child`, so the planned control could
  not turn any test red (Sonnet's finding, confirmed in tree.lisp).
- PHASE-01 · decided · forked although the main copy is dirty (foreign files
  only); the fork's base is an explicit committed revision.
- PHASE-01 · finding · pi's jail cannot run git in the fork (its `.git` file
  points to the main repo's `.git/worktrees/`, outside the jail); the seat
  runs git diff / commit itself.
