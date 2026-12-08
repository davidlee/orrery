# Notes SL-020: Scrolling, minimal: a root-only run-h rule and a focus-following camera

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-08 · reconcile → done (REV-025 done) · 34d5e9f3

### Produced

- PHASE-01..03 landed on main: 5327273f, 46a8706e, f3d18425.
- Audit fixes (not yet promoted to main/stable): 6b8cc745 (wrap-root
  refuses a root-only root; ISS-025), 1d1825ad (camera kept within the
  strip's ends; RV-093 F-9).
- RV-093 (audit ledger, ## Reconciliation Brief written); RV-091 done.
- DEC-218, DEC-222 amended (user rulings on RV-093 F-9, F-2).
- ISS-025 resolved; ISS-026 open (RV-093 F-7).
- REV-025 done (ADR-004, SPEC-002, REQ-013 → in-progress); notes on
  CPT-003, DEC-018, DEC-192, DEC-219; RV-093 ## Reconciliation Outcome.

### Learned

- Property clauses can all hold while an invariant the design states in
  prose fails: "columns that fit never scroll" had no clause (RV-093 F-9).
  → mem.pattern.orrery.prose-invariants-need-a-property-clause.
- A root-only rule needs every root-replacing model path checked, not only
  the rule-naming commands (RV-093 F-2). No memory: DEC-222 (amended) and
  design § Where a rule reaches a container own it.
- mem.pattern.orrery.live-session-checks — the session runs stable;
  inspect and hot-load through slynk under `call-in-wm`.

### Open

- ASM-004 (single output; IMP-102).
- REQ-013 criterion 3 (presets, per-column widths).
- Promote 6b8cc745..1d1825ad (`just promote`) — user's call, at close.

## Implementation run

Seat: `/super-orchestrator`, started 2026-12-08. Charters C1=PHASE-01,
C2=PHASE-02, C3=PHASE-03, strictly serial. Sketch: `orchestration.md`
(rulings, per-phase tiering, parking). Authority: design.md (locked) >
plan.toml > the sketch.

**Where.** jj workspace `.worktrees/sl-020` (`sl-020@`), base `ffa47730`
(`xtnpnkwy`, `default@-` at preflight). `.envrc` copied and allowed;
`CL_SOURCE_REGISTRY` names the workspace. Code: `jj commit <paths> -m …`
in the workspace, explicit paths only. Doctrine verbs in the main copy,
except `slice verify-vt 20 -p .` and `slice phases 20 -p .` (workspace).
`record-delta 20 PHASE-NN --commit <sha> --force` runs **after** the
`completed` flip.

**Main copy is not ours.** At preflight it held other sessions'
uncommitted work: `flake.nix`, backlogs 024/025/099, a jj memory, four
observation records. Never commit, revert or gate those. The workspace was
clean. SL-019 runs alongside in `.worktrees/sl-019` (DEC-221 merge rule;
see the sketch).

**Host gate** (workspace root, fresh shell): `nix develop -c just gate`
and `nix develop -c just perturb`. Baseline at `ffa47730`: unit
8249/8249, lint 0 warnings. Perturb first run: 18/19, cursor/session
`SESSION-SCRIPT-STARTS-ORRERY-THEN-LOADS-THE-INIT-FILE` failed (the
ISS-023 flake; log in a vanished nix-shell tmp dir); rerun 19/19, exit 0.
PHASE-03 runs `just integration` once.

**quotient** (probe 2026-12-08, `implement` form, `cwd` = workspace):
accepted; root writable; `sbcl`, `just`, `shellcheck`, guarded `git`
present; `jj`, `nix`, `direnv` absent. `just test` 8249/8249 and `just
lint` 0 warnings, equal to the host: no sandbox-only failures, no form
change. The sub-orchestrator runs jj diffs and commits. Never run a host
gate and a jail compile at once in this tree (shared
`~/.cache/common-lisp`).

**Env.** `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` and
`CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` unset: spawns run in the background
(parents woken by notification); Sonnet/Opus available to charters.
Permission mode: auto.

**Owed.** PHASE-01/EX-8 (VH-1) and PHASE-03/VH-1: the user's river checks
after C3, before audit (user ruling). Codex: one review on PHASE-02
(`gpt-6.2-sol`), one reserve held by the seat for a twice-failed phase.

### Runs, PHASE-01 (C1)

- **Sheet.** Ledger staleness check: design.md unchanged since the
  ledger's commit, 101 quotes verbatim, section set unchanged: not stale.
  EN-2: workspace clean; SL-019 not landed on this line.
- **Red tests: Sonnet** (`capsule-worker`; reason: root-only cases must
  bind `*rules*` and aim at a non-root container precisely, or they pass
  vacuously). t/rules.lisp (suite `run-h-rule`), t/direction.lisp,
  t/commands.lisp, t/cell.lisp, t/layers.lisp. Red: 8295 checks, 15 failed
  across 9 tests. Reasons: `run-h` undefined (4 rules tests); facade lacks
  `run-h`; set-rule below the root and group with run-h neither warn nor
  refuse; cycle-rule below the root lands on the root-only rule; untraited
  `run-h` moves b to the front on `:top` (no axis). Green before code, as
  guards: the two resize rows (bite once `run-h` has an axis),
  set-rule at the root, cycle-rule from/at the root, group without a
  partner, the `:last` cell row. Lint 0.
- **Code: pi `implement`** (deepseek-flash, $0.064, hit the 60-request
  ceiling before answering; edits had landed). It also guarded
  `wrap-root` in src/model/direction.lisp against a root-only root, to
  pass the test writer's `b :top` → unchanged assertion. Out of scope and
  against DEC-222 / VA-1 (model reads the trait): C1 reverted it and
  dropped that assertion (ISS-025). Also fixed a stray trailing newline in
  the REPL docstring.
- **Review: pi `judgement`** ($0.072, 37 requests, final). No blocker.
  Accepted: a `run-h` traits test (`:axis` was unpinned: the direction
  test passes axis-less); `is-refused` now checks the tree is the very
  same object (`is-command-noop`); cycling comment narrowed; root read
  factored into `edit-command-container-knowing-root` (one place for the
  read-once rule, C-53); `rule-traits-root-only-p` and `run-move-edge`
  exported beside their siblings. Rejected: pin `run-width`'s 1/2 default
  (STD-001, ledger C-12/C-13); rename the `:last` cell test (a run-h
  child's column order is VT-1's); derive `column-forms` from the rect
  (literal expectations read better).
- **VA-1** (C1, grep): `run-h` in neither `*rules*` (src/wm/cell.lisp) nor
  `*built-in-rules*`; `rule-root-only-p` read in src/ only by
  commands.lisp; tree.lisp untouched (tree-set-rule, tree-group,
  container).
- **Controls** (each red, then restored; final code):
  root-p always true (the root check gone) → 7 checks red (set-rule
  below the root, group); root-p never true → 5 red (set-rule and
  cycle-rule at the root); `next-rule` ignoring `root-p` → 1 red ("steps
  past it and keeps cycling"); `group` asking before it has a partner → 1
  red ("stays silent without a partner"). The sketch's "root read against
  the edited tree" cannot go red: the cell's stored tree, the tree the
  edit receives, and `stamp-ids`' answer are the same object, so reading
  inside the edit (or `edited-tree` of identity) is indistinguishable by
  any test. Read-once (C-53) is verified by reading the code, not by a
  test. A refusal that returns a rebuilt container also stays green
  (`container-with-rule` of the same rule keeps the tree `eq`).
- **Gate** (workspace, fresh `nix develop`): `just gate` 8299/8299, lint 0
  warnings. `just perturb`: ISS-023 (`SESSION-SCRIPT-STARTS-ORRERY-THEN-
  LOADS-THE-INIT-FILE`) failed on 3 of 5 runs, a different row each time
  (cancel-keys; keymap-passthrough + keymap-resize-mode; entry-policy),
  host load average 9-10 (other sessions); final run 19/19, exit 0.
- **Commit** `31a0043f` (`mwykxtkm`) in the workspace. PHASE-01
  `completed`; `record-delta 20 PHASE-01 --commit 31a0043f0055 --force`;
  `verify-vt 20 -p .`: PHASE-01 VT-1..VT-5 PASS (later phases' rows
  expected red).
- **Owed:** EX-8 (VH-1, river check), user ruling: after C3, before audit.

### Runs, PHASE-02 (C2)

- **Sheet.** Ledger staleness: design.md last changed 7e70c963, before the
  ledger; 100/101 quotes verbatim (C-99 quotes RV-087 F-4, not design): not
  stale. 51 PHASE-02 rows copied to the sheet. EN-2: workspace clean;
  SL-019 not landed, so the `:margin` read is `container-params`. Spec for
  both workers: workspace `.doctrine/state/slice/020/phase-02-spec.md`.
- **Red tests: Sonnet** (`capsule-worker`; reason: oracle precision, RV-087
  F-4 is about a property passing vacuously). t/camera.lisp (suite
  `camera`, 8 tests), t/plan.lisp (suite `camera-plans`, 5), t/neighbour.lisp
  (1), t/properties.lisp (`:root-rule`, `random-params` run-h case, the
  property with moved/still counts), `camera-at` in t/fixtures/plans.lisp.
  Red: 8314 checks, 15 failed (15 tests), all `ORRERY.MODEL::CAMERA`
  undefined; no pre-code guards. Finding: the plan's "tab-hidden recent
  tile" row cannot arise from one history (`recent-child` makes the recent
  window's tab active); Sonnet tested the leaf-step rect instead, and the
  hidden case came back as RV-091 F-1 (below).
- **Code: pi `implement`** (deepseek-flash, $0.048, 36 requests, final,
  stayed in its file list). camera.lisp verbatim from the design;
  `placement-with`, `container-entry-with` (hidden-* one-line callers);
  plan camera slot, `plan-with`, header "nine parts"; `show-camera` with
  helpers `moved-rect`, `moved-placement`, `moved-container-entry`,
  `moved-plan`; five exports. No miss.
- **Controls** (EX-7 / VA-1; by hand, scratch redefinitions, real code
  restored): never-moving `show-camera` → property red (clause 1, and
  "0 trials moved" fails the non-vacuity check); margin-triggered rule
  (moves when the tile is inside but within the margin) → property red
  (clause 2, "a tile in view moved the camera"). C2's first margin-trigger
  draft wrongly fell back to `camera-following` (itself still-when-in-view)
  and stayed green; corrected. `grep camera-x` in src/ and t/: only
  src/model/camera.lisp.
- **Review: Codex** `gpt-6.2-sol`, effort high, one call, thread
  `01a25123-8c53-70c3-8970-6fd2d273f1a3`, ledger RV-091 (raised as it
  went, concluded). 4 minor: F-1 hidden recent target untested → fixed
  (row with the history replaced by `(c)`); F-2 a fixed 16 margin passes →
  fixed (`:margin 0` row, 313); F-4 a float leading the history untested →
  fixed (`(z d c)` row); F-3 camera translation can leave river's 32-bit
  range under absurd negative padding → follow-up ISS-026. Each new row
  checked red against its mutant (skip-hidden, first-entry-only, fixed-16).
  Raiser verification of the dispositions is owed (no second Codex call).
- **Gate** (workspace, fresh `nix develop`): `just gate` 8417/8417, lint 0.
  `just perturb`: run 1 ISS-023 (`SESSION-SCRIPT-STARTS-ORRERY-THEN-LOADS-
  THE-INIT-FILE`, under new-window-policy and cursor-theme; log kept at
  workspace `.doctrine/state/slice/020/p2-perturb-fail.log`), load ~9.7;
  run 2 19/19, exit 0.
- **Commit** `b40e91ad` (`tzwprzpp`) in the workspace. PHASE-02
  `completed`; `record-delta 20 PHASE-02 --commit b40e91ad4733 --force`;
  `verify-vt 20 -p .`: PHASE-02 VT-1..VT-4 PASS (PHASE-03 VT-2 red as
  expected).

### Runs, PHASE-03 (C3)

- **Sheet.** Ledger staleness: design.md last changed 7e70c963, before the
  ledger: not stale. 22 PHASE-03 rows plus variances C-63, C-40 copied to
  workspace `.doctrine/state/slice/020/p3-rows.txt`; worker spec
  `phase-03-spec.md` there. EN-2: workspace clean; SL-019 not landed.
- **Red tests: pi `implement`** (deepseek-flash, $0.095, hit the
  60-request ceiling while its `just test` ran; edits had landed). Caller
  updates across t/ (camera `nil` for plans never shown, `(origin-camera)`
  into `replan`/`evaluate-cell`, `:camera (plan-camera plan)` in
  `drag-live-under`, `outline-wm`, t/chrome-applier.lisp); `*strip-area*`,
  `strip-style`, `*strip*`, `strip-plan` moved to t/fixtures/plans.lisp; the
  three EX-4 rows. Misses fixed by C3: the moved fixture comment lost its
  `;;;` on six lines (read error); `with-rule-functions` given `run-h`
  unquoted. Red (host): 8349 checks, 51 failed — 24 wrong argument count,
  14 odd &key (camera read as `:zoom`'s key), 8 unknown `:camera` key, 1
  `cell-camera` undefined, 1 (fixed quoting). No pre-code guards.
- **Code: pi `implement`** ($0.036, 33 requests, final, stayed in its file
  list): `plan-current-p`, `drag-live-p`, cell slot + `cell-camera`, header,
  `evaluate-cell`, `replan`, `plan-inputs`, `drag-live-in-p`,
  `drag-start-site`, export from orrery.wm only. No miss.
- **Review: pi `judgement`** ($0.111, 45 requests, final). No blocker or
  major; design conformance confirmed. Accepted: drag camera untested
  (added `a-drag-is-not-live-when-the-camera-moved`, t/drag.lisp); origin
  camera at make (assert in `cell-defaults`); camera-before-floats order
  untested (added `evaluate-cell-moves-a-strip-and-not-its-floats`);
  only-replan-writes unverified (`cell-remove-windows` row in the
  replan-follows test); bind `plan-camera` once in `replan`; packages and
  cell.lisp header comments name the camera. Rejected: `check-type` on the
  camera (no production path passes nil; design silent); single default in
  the cell struct (mirrors `floating`); derive `strip-wm` from `*strip*`
  (distinct five-column fixture, geometry stated).
- **Controls** (each red, then restored): `replan` stores the plan's
  camera unconditionally → 3 checks red, "a failed evaluation … leaves the
  strip where it was"; `plan-current-p` ignores the camera → 2 red,
  `plan-current-p-is-true-only-for-the-camera-the-plan-records`;
  `show-floating` before `show-camera` → the floats row red; `drag-live-p`
  passes nil for the camera → the drag row red, and 32 drag-session tests.
- **ISS-026** stays deferred: § Who holds the camera requires no range
  guard on shown entries.
- **Gate** (workspace, fresh `nix develop`): `just gate` 8441/8441, lint 0.
  `just perturb`: run 1 ISS-023 (`SESSION-SCRIPT-STARTS-ORRERY-THEN-LOADS-
  THE-INIT-FILE`, under read-deadline; log at workspace
  `.doctrine/state/slice/020/p3-perturb-fail.log`); run 2 19/19, exit 0
  (load ~10 by then). `just integration` once: 1036/1036.
- **Commit** `667acb7f` (`xwkrwwwz`) in the workspace. PHASE-03
  `completed`; `record-delta 20 PHASE-03 --commit 667acb7f800a --force`;
  `verify-vt 20 -p .`: PHASE-03 VT-1, VT-2 PASS (and every earlier VT).
- **Owed:** PHASE-03/EX-6 (VH-1, river check), with PHASE-01/EX-8: the
  user's, before audit.

### Landing (seat, 2026-12-08)

- User: "land it". The river checks (PHASE-01/VH-1, PHASE-03/VH-1) were
  not reported before landing; EX-8 and EX-6 stay owed.
- Found `main`/`stable` already moved by a promote of `default@-` to
  `59ad7a14` (doctrine only; not by this seat). Rebased the three code
  commits onto it without conflict: PHASE-01 `5327273f`, PHASE-02
  `46a8706e`, PHASE-03 `f3d18425`.
- `just promote f3d18425`: gate 8441/8441, lint 0; integration 1036/1036
  (78.8 s, over its 75 s budget); `main` and `stable` → `f3d18425`.
- Rebased the main copy's `default@` onto `f3d18425` (other sessions'
  uncommitted files kept), so a later promote of `default@-` keeps the code.
- Re-recorded each phase delta to its landed commit; `verify-vt 20 -p .`
  passes all eleven VTs.
- Workspace `.worktrees/sl-020` kept until audit; never forget it before
  the commits are reachable from `main` (they now are).

## Audit (RV-093, 2026-12-08)

Ledger RV-093 (`doctrine review show RV-093`): 9 findings, all verified.
F-1 river check, F-2 ISS-025 and F-9 camera overscroll fixed now; F-3..F-6
design-wrong → brief; F-7 follow-up ISS-026; F-8 tolerated.

- **Gate.** main at 8e393563: 9412/9412, lint 0. After 6b8cc745: 9416,
  perturb 19/19 (rerun after one ISS-023 flake). After 1d1825ad: 9437,
  lint 0, perturb 19/19. Integration not rerun since landing (1036/1036).
- **River check (PHASE-01/VH-1, PHASE-03/VH-1).** Run by the user,
  2026-12-08, on stable 8e393563 with both fixes hot-loaded; user: pass.
  PHASE-01/VH-1 ("no camera yet") is unrunnable on landed code;
  PHASE-03/VH-1 covers its assumption (substitution stated to the user).
  The check surfaced ISS-025 in use (a vertical move wrapped the strip,
  then cycle-rule turned the new root to master-stack) and F-9 (camera
  −25/+25 at the ends; a fitting strip hopped).
- **ISS-025 fix (6b8cc745).** `wrap-root` (src/model/direction.lisp)
  refuses a root-only root. Red/green: t/direction.lisp
  a-move-across-a-run-h-root-never-wraps-it.
- **F-9 fix (1d1825ad).** `camera-within` (src/model/camera.lisp) over
  `run-extent` (src/model/builtin-rules.lisp), composed in `show-camera`.
  Bounds round outward: the property found a half-pixel strip edge where
  the leaf step rounds a tile 1 px past the inward-rounded viewport.
  Property clause 4 added; clause 2 holds from a camera in bounds.
  Control: before the clamp the property failed (camera −536 outside
  0..0). `*strip*` gained column f and `strip-wm` column h so their rows
  stay mid-strip; two rows starting past the end were rewritten.
- **Not promoted.** main/stable still 8e393563; the user's session runs
  `.worktrees/stable` with both fixes hot-loaded (lost on restart until
  promoted).
- **Live inspection.** orrery's slynk listens on 127.0.0.1:4008. A
  read-only form under `orrery:call-in-wm` reads WM state; a bad smoke
  call there leaves a debugger in the user's Sly (happened once). The
  user's init.lisp now has `show-tree` and a `strip` command (⅓ width).
- **Not done here.** Conformance (`slice conformance 20`) stays red
  until reconcile's selector edits (F-5); the audit fix commits sit
  outside the phase-delta registry (`src/model/direction.lisp` is
  scope-relevant).

## Autonomy log

<!-- one line per envelope decision: phase · what · why · tier (decided / deferred / escalated) -->
- PHASE-01 · reverted pi's root-only guard in `wrap-root` (direction.lisp) and dropped the `b :top` → unchanged test assertion · design does not decide it; guard contradicts DEC-222 and VA-1 · decided
- PHASE-01 · a vertical move on a run-h root wraps the strip below a new root (shipped path that nests a root-only rule; design says none ships) · ISS-025, for audit/reconcile · deferred
- PHASE-01 · factored the root read into `edit-command-container-knowing-root`; exported `rule-traits-root-only-p` and `run-move-edge` beside siblings (beyond EX-5's list, model package only; facade unchanged) · review nits, DRY, test needs the symbol · decided
- PHASE-01 · sketch control "root read against the edited tree" replaced by root-p-always/never controls · the named variant is untestable (same object) · decided
- PHASE-02 · "tab-hidden recent tile" row (EX-5) built by replacing the evaluated plan's history (`plan-with :history '(c)`): from one history the recent tile is always the active tab · the row as written is unreachable; RV-091 F-1 · decided, flag for audit
- PHASE-02 · Sonnet registered t/camera.lisp in the test system and added `camera-at` to t/fixtures/plans.lisp; plan tests got their own suite `camera-plans` · tests must load red; STD-003 · decided
- PHASE-02 · RV-091 F-3 (shown entries can leave river's 32-bit range under absurd padding) → ISS-026 · outside the design's text; PHASE-03/audit concern · deferred
- PHASE-03 · test callers pass camera `nil` for plans never shown by `show-camera` (their recorded camera) and `(origin-camera)` into replan/evaluate-cell · truthful inputs, not tautological `(plan-camera plan)` · decided
- PHASE-03 · moved `*strip-area*`, `strip-style`, `*strip*`, `strip-plan` from t/plan.lisp to t/fixtures/plans.lisp · shared by t/cell.lisp rows; STD-003 · decided
- PHASE-03 · four review-driven rows beyond EX-4 (drag camera, origin at make, floats unmoved through evaluate-cell, removal keeps camera) · each pins a design rule a mutant otherwise passed · decided
- PHASE-03 · ISS-026 left deferred · PHASE-03's design text requires no guard on shown entries · deferred

## Plan approval and orchestration rulings (2026-12-08)

- User: "plan agreed" — PHASE-01/EN-1's approval.
- Execution: `/super-orchestrator`, unattended, in jj workspace
  `.worktrees/sl-020`; sketch in `orchestration.md`.
- River checks at the end (user): PHASE-01/EX-8 is recorded as owed and
  does not block PHASE-02.
- Codex (user): one review planned (PHASE-02, `gpt-6.2-sol`), one in
  reserve for a twice-failed phase. Models listed 2026-12-08: tiers current.

## Design triage (2026-12-07, exploring)

Source: `research/research.md` (cross-thread findings 1–8).

### Shaping decisions already made (user)

- DEC-217: root-only rule, cell-owned camera.
- New windows at the end: the context's new-window position set to `:last`
  (DEC-097's existing slot). No new code.
- Minimise perturbation rows (each row lengthens the default-perturbation
  run, POL-002).

### Constraining governance

ADR-004 §6 (rules never see the style; gaps applied per leaf), ADR-004 §7
(pure step after evaluation, precedent `show-floating`), ADR-003 (pure L1
decisions), CPT-001 (camera is cell view state), DEC-028 (edge handler
returning its own container = edge cannot move), DEC-018 (move follows the
rule's axis), POL-001/002, STD-001..003.

### Open questions (design run inquiries)

Camera: where computed, stored, compared; its inputs when focus is a float,
absent, or zoomed; its lifetime. Width and margin: params or style. Root-only
guard and what a refused `set-rule` does. Strip resize and move. Test fan-out
of `*built-in-rules*`.

### Risks

- A camera change not compared by `plan-current-p` leaves a stale plan
  "current" (drag preview).
- `*rules*` reversed under perturbation: a listed `run-h` could become the
  default root.

### Assumptions

- river positions a window past the output edge without complaint (SL-016
  float overhang relies on it).
- Translating tiles preserves directional-neighbour answers (centre
  comparison is translation-invariant).

## Design review passes (2026-12-08)

One adversarial pass, RV-087: 13 findings (1 blocker, 4 major), all answered
and integrated; DEC-218 and DEC-222 amended on the user's rulings (F-1, F-3).
No further pass: the user wrapped the review ("review wrapped. design
accepted"). A further pass would probe the amended camera-following rule
(the capped landing margin, the wide-tile case) and the root check read
before the edit; RV-087's F-4 control and the property's three clauses carry
that into planning.
