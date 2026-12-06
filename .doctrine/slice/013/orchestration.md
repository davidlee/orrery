# SL-013 orchestration sketch

The seat (`/super-orchestrator`) owns this file and updates it during the run.
It is a starting point, not a contract. Authority stays in `design.md`
(locked, run revision 65), `plan.toml` (6 phases, accepted by the user
2026-12-06) and `commitment-ledger.toml` (148 rows; two plan-stage
variances, on C-28 and C-137). Precedents: SL-011's run
(`.doctrine/slice/011/orchestration.md`, its notes § Implementation run and
§ Autonomy log) and SL-012's sketch (`.doctrine/slice/012/orchestration.md`).
This sketch reuses their standing facts where they hold and states only what
differs.

```
seat (super-orchestrator; human may be away)       workspace .worktrees/sl-013
  ├── preflight  jj workspace · direnv allow · doctrine state · quotient probe in the workspace · baseline
  ├── C1  PHASE-01            marks on the child, child-with at every rebuild site     S tests, pi code, pi review, controls
  ├── C2  PHASE-02            the shown plan: occurrence-zoom, show-zoom, chrome       S tests, pi code, pi review, controls
  │     ── rebase onto the default line (seat) ──
  ├── C3  PHASE-03            zoom-operations, replan :zoom, arrange sends client state S tests, pi code, O review
  ├── C4  PHASE-04            client request handlers, capabilities, output removal    S tests, pi code, pi review
  │     ── rebase onto the default line (seat): picks up whatever SL-012 has landed ──
  └── C5  PHASE-05, PHASE-06  toggles, keys, move-to-context, headless; SL-012 seams   S tests, pi code, host headless
        each Cn = a fresh sub-orchestrator (agent type `sub-orchestrator`)
```

**Order: serial, array order 01 to 06.** Each phase needs the one before it
(plan.md § Sequencing). Nothing in SL-013 runs in parallel with itself. The
parallelism is with SL-011 and SL-012, which run in the default workspace.

**Charter sizing.** PHASE-01 and PHASE-02 are pure model work, but each has a
large test table, so each gets its own charter. PHASE-02 is the largest
phase; if C2 runs high, it splits off EX-6 and EX-8, the chrome criteria
(plan.md § Notes). PHASE-03 changes what river receives, so it gets a charter
and an Opus review. PHASE-04 gets one charter. PHASE-05 and PHASE-06 share
C5: PHASE-06 is small and depends on reading SL-012's state, which the seat
refreshes by the rebase just before C5. If C4 ends with context to spare, the
seat may still not fold PHASE-05 into it: the rebase must come between them.

## Where this runs: a jj workspace of its own

SL-011's run holds the default workspace (the repo root). SL-012 is planned
to run there after SL-011 halts. SL-013 runs in a jj workspace at
`.worktrees/sl-013`, which follows the precedent of `.worktrees/nanoid` and
`.worktrees/backlog-wins`. `.worktrees/` is ignored by the repo, and ASDF
does not scan it (CHR-002).

- **Create it (seat, preflight, human present):**
  `jj workspace add .worktrees/sl-013 -r <SL-013 tip>`. The tip is the
  commit "plan accepted; PHASE-06 tree-swap-items seam; status ready" or a
  later SL-013 doctrine commit. Then `direnv allow .worktrees/sl-013`.
  `.envrc` sets `CL_SOURCE_REGISTRY` from `$PWD`, so the workspace builds
  its own sources. Check by running `direnv exec .worktrees/sl-013 env` and
  confirming `CL_SOURCE_REGISTRY` names the workspace.
- **Doctrine runs inside the workspace.** Its state tree is gitignored and
  belongs to the checkout. The `nanoid` workspace holds its own
  `.doctrine/state/slice`. So in the workspace run
  `doctrine slice phases 13` once, to materialise the sheets, and run every
  doctrine verb (phase status, `verify-vt`, `record-delta`, notes) from the
  workspace root. Authored edits (`notes.md`, `plan.toml`,
  `commitment-ledger.toml`) are committed in the workspace, on SL-013's line.
  The default workspace must not edit SL-013's files during the run. Its
  state tree's SL-013 phase sheets go stale; nothing reads them.
- **Each phase's commits go to the workspace's line**: `jj commit <paths>`
  from the workspace root, code and `.doctrine/` in separate commits. The
  workspace has no other writers, so `jj st` there should show only the
  phase's files. Anything else is an interrupt.
- **pi in the workspace.** Give pi runs `cwd = /home/david/dev/orrery/.worktrees/sl-013`.
  The quotient policy roots include `/home/david/dev/orrery`. Preflight must
  prove that a write-form run there edits workspace files and runs
  `just test` green, because a form approved for the repo root may not cover
  the subdirectory.
- **fasl cache.** ASDF keys `~/.cache/common-lisp` by the absolute source
  path, so the workspace's fasls are separate from the default workspace's.
  The SL-011/SL-012 rule "never run a host gate and a jail compile at the
  same time" still applies *within* this workspace.

### Rebasing onto the default line

SL-011 and SL-012 commit on the default workspace's line. SL-013 must follow
that line, because PHASE-06 reads what SL-012 has landed, and because the
slice lands after them.

- **When:** at preflight, before C3, and before C5. The seat does it, only
  between charters. Never rebase while a charter is running.
- **How:** from the workspace, `jj rebase -b @ -d 'default@-'`. That moves
  SL-013's line onto the last commit the default workspace made. If the
  other seat is mid-phase, `default@-` is still a commit that seat made at a
  phase boundary. Check with `jj log` that it is a phase or doctrine commit,
  not a half-phase, before taking it. Then run the host gate in the
  workspace.
- **Expected conflicts**, and who resolves them:
  - *lists both sides add to*: `src/packages.lisp` exports, `orrery.asd`
    components, `t/layers.lisp`, `t/fixtures/requests.lisp`,
    `t/plan.lisp`'s plan slot table. Resolve as the union. Sonnet does it and
    the host gate proves it. Decide and log.
  - *the two semantic seams* (plan.md § Notes; PHASE-06/EX-1, EX-4):
    `plan`/`container-entry` slots in `src/model/plan.lisp`, and the swap
    edit in `src/model/tree.lisp`. Opus resolves them, and the PHASE-06
    tests must pass on the result. If they land in the rebase before C5,
    C5's PHASE-06 owns them. If they land at any other rebase, the seat
    resolves them with Opus and logs the result for PHASE-06 to verify.
  - *anything else in a source file a phase owns* is an interrupt, unless
    the resolution is the union of two additions.
- **No landing.** The run never moves `main` or `stable`, and never touches
  the default workspace's working copy. Landing comes after `/audit` and is
  the human's act (`just promote`).

## SL-012 in parallel

- **Names.** SL-012's swap edit is assumed to be `tree-swap-items`. It
  exchanges two items, windows or containers, following SL-014's vocabulary
  (user, 2026-12-06). SL-012's `plan.toml` still says `tree-swap-windows`
  (PHASE-07). The rename is for SL-012's seat or a design revision, not this
  run. PHASE-06 matches whichever name has landed and logs the rename as a
  variance if it is still `tree-swap-windows`.
- **Seams** (all in PHASE-06; the rebase before C5 brings in whatever has
  landed):
  1. SL-012 PHASE-04 adds `area` and `history` to `plan`, `content` to
     `container-entry`, and `plan-current-p` and `hit-tile`. The shown plan
     must keep them (PHASE-02/EX-5 keeps every plan slot `show-zoom` does
     not change), and `hidden-entry` must copy `content` (PHASE-06/EX-1).
  2. SL-012 PHASE-07 adds `tree-swap-items`. It rebuilds children through
     `child-with`, and the marks-survive table gains two rows (PHASE-06/EX-4).
  3. If either has not landed when C5 runs, the hand-off (PHASE-06/EX-2,
     EX-4) goes to SL-012. A **backlog item** linked to both slices is the
     default, because SL-012's plan belongs to its seat. Create it with
     `doctrine backlog new`, cite it in SL-013's notes, and push a
     notification to the human naming it.
- **SL-012 lands second (the likely order).** Then the `child-with` rule,
  the marks invariant and the `hidden-entry` slot list are already in the
  tree SL-012 rebases onto. Its own tests will not catch a dropped mark. The
  marks-survive table will catch it, provided the hand-off item adds the
  swap rows. That makes the backlog item load-bearing; do not skip it.
- **Shared machine.** Both seats run host gates, headless river and foot.
  Each headless river has its own socket (`t/headless.lisp`), so they do not
  collide. CPU contention can still stretch bounds. A headless failure while
  the other seat's gate is visibly running (`pgrep -a river`) is re-run once
  when it is quiet before any diagnosis, and the re-run is logged. A failure
  that repeats when quiet is a bug (SL-012's "no timing" rule).

## Standing facts for every charter

Inherited from SL-012's sketch § Standing facts, with these differences.

- **jj, not git.** Commit with `jj commit <paths> -m …` from the workspace
  root, by explicit path. Never `git stash` or `git checkout`. Code and
  `.doctrine/` go in separate commits.
- **Host gate** in the workspace: `direnv exec .worktrees/sl-013 just <recipe>`,
  run from the workspace root: `test`, `lint` (0 warnings and the layer
  check, POL-001), `integration` from PHASE-03 on, and `style-independence`
  (POL-002). It is required at slice end. Run it at the end of PHASE-04 (the
  new `*client-maximize*` row) and PHASE-05.
- **Known noise.** ISS-008: lint can fail on a cold fasl cache, and the
  workspace's first lint *will* be cold, so run lint twice before
  diagnosing.
- **pi's jail** runs `just test` and `just lint` only. It has no `jj`, no
  `nix`, a private `/tmp`, and no headless river. The sub-orchestrator runs
  `t/zoom-headless.lisp` and `just integration` on the host.
- **Cite file and function, never a line number.**
- **Write less code.** `child-with` is the one copying constructor, and no
  other site lists `child`'s slots (PHASE-01/EX-3). `hidden-placement` and
  `hidden-entry` are the only other slot-listing copies. One
  `window-zoom-requested-p` lookup (PHASE-03/EX-4). One command helper
  serves both toggles (PHASE-05/EX-1). `zoom-operations` is the only sender
  of client zoom state (PHASE-03/EX-5). Arrange and render get **no**
  fullscreen special case (design § Open points). If PHASE-05's headless
  test shows river misplacing the window, that is a consult, not a patch.
- **User values.** Tests bind `*client-maximize*` and supply their own keymap
  (STD-001). Tests state behaviour (STD-002); PHASE-02/EX-7 states why its
  slot equality is behaviour. Use one helper per idea in `t/fixtures/`
  (STD-003). Indent with two spaces.
- **New files** (set by the criteria): `t/zoom.lisp` goes in `orrery/tests`
  (PHASE-03/EX-10) and `t/zoom-headless.lisp` in `orrery/integration`
  (PHASE-05/EX-8). A shared builder, such as a cell with a marked window,
  goes in `t/fixtures/`.
- **Ledger.** At each `/phase-plan`, run the staleness check
  (lib:reference/commitment-ledger.md § Refresh after a design revision),
  then copy the phase's governing rows' quotes into the sheet. Sonnet does
  the bookkeeping; the sub-orchestrator decides what counts as a variance.
- **Reviews.** RV-054 and RV-055 (design) and RV-056 and RV-057 (plan) are
  concluded. Do not reopen them. RV-055 F-14 (`*client-maximize*` at the
  REPL) is documented, not fixed (PHASE-04/EX-3).
- **Negative controls.** Every red-first test is shown red. The named
  mutations below are each run in a scratch copy whose system the harness
  actually loads (SL-011 C1 lesson). `touch` the sources after copying.
  Record the failing count in the phase notes.

## Per phase

Tier key: **pi** is the `implement` or `judgement` profile via quotient;
**S** is Sonnet (`capsule-worker` with a model override); **O** is Opus.
Each Claude spawn logs its reason.

| phase | phase-plan | tests | code | verify | review | main risk → mitigation |
|---|---|---|---|---|---|---|
| 01 marks | S drafts the sheet and ledger quotes | S: `t/tree.lisp` marks-survive table (resize, directional move, regroup within and across containers, insert beside, swap, promote, collapse, rule change), the window-only invariant after each edit, `with-mark` and `tree-set-marks` (EQ when unchanged, either key order, type errors), and `toggled-marks`'s six cells | pi: types, `child` slot, `child-with`, the six rebuild sites and collapse, mark functions, `toggled-marks` | host gate; `verify-vt`; VA-1 lists the sites | pi `judgement`: no slot list outside `child` and `child-with`; `tree-group` reads the old child before removal | A site keeps building `(child item weight)` and drops marks silently → **controls**: revert `tree-group` to `(child window)`, then collapse to `reitem`; each must turn the table red |
| 02 shown plan | S drafts | S: `t/plan.lisp` every EX-7 case (marked-p, occurrence-zoom, requested-zoom, toggled-marks via occurrence-zoom, show-zoom EQ / maximised with and without reserve / fullscreen / not active / nested, hidden copies, render-operations); `t/chrome.lisp` EX-8 | pi: `requested-zoom`, `marked-p`, `occurrence-zoom`, plan `zoom`, `hidden-placement`, `hidden-entry`, the moved active walk, `show-zoom`, `plan-zoom-of`, the ring skip | host gate; `verify-vt` | pi `judgement`: `show-zoom` keeps every plan slot it does not change (C-28 variance); `active-window`'s behaviour is unchanged | The maximised rect is computed from the cell area, not the root entry, so padding and gap are lost → the sole-window equality test pins it. **Controls**: show-zoom uses the first window instead of the active child (the not-active test goes red); maximised uses the root rect without `leaf-placement` (the equality test goes red) |
| 03 client state | S drafts | S: `t/plan.lisp` zoom-operations (six transitions, three from `:fullscreen-lost`, output named, no-op, not in the plan); `t/zoom.lisp` stored shown plan, informed once, context switch | pi: `zoom-operations`, window slots, `zoom-inputs`, `replan :zoom`, `window-zoom-requested-p`, `wm-zoom-inputs`, `arrange`, six `send-operation` cases, the requests fixture, asd and exports | host gate incl. integration (the first phase that changes what river receives); `verify-vt` | **O review** (reason: request order inside a manage sequence and informed-state bookkeeping are where protocol errors and repeated configures come from; RV-054 F-15 sat here) | Existing tests that assert exact request sequences break → find them before editing (`requests-sent` users: t/cell, t/seat, t/context, t/commands, t/chrome-applier, t/workspaces, t/layer-shell). Fix each by stating the new behaviour, not by loosening it. **Controls**: arrange skips recording informed-zoom (the second-arrange test goes red); zoom-operations walks live windows instead of plan windows (the context-switch test goes red) |
| 04 client requests | S drafts | S: `t/zoom.lisp` through the river handler generic functions (fullscreen clears fullscreen marks everywhere; maximise only under `*client-maximize*`; not active → stored, then informed; before adoption; the browser example; capabilities; output removal of the laid-out output and of another one); `t/seat.lisp` and `t/cell.lisp` adoption sequences | pi: `client-requests`, four handlers, `*client-maximize*` with the F-14 docstring, `set_capabilities`, the output-removed record, exports, perturbation row | host gate incl. integration and `style-independence`; VA-1 (F-14 docstring) | pi `judgement`: handlers translate only; no handler requests a manage sequence | The output-removed comparison runs after `wm-outputs` drops the output, so it always names a survivor → **control**: move the comparison after the drop (the removal test goes red). A maximise handler that ignores the variable → **control** (the dropped-without-it test goes red) |
| 05 toggles, e2e | S drafts | S: `t/zoom.lisp` toggle table rows, `:off` over a request, only the focused occurrence changes, directional focus and move under a zoom, the switcher preview, REQ-015 tiled, move-to-context both cases, a new window ends the zoom; `t/zoom-headless.lisp` toggle in and out | pi: command helper, `toggle-fullscreen` and `toggle-maximized` (facade), Super+f / Super+m, `move-to-context` marks, asd | **host only**: `t/zoom-headless.lisp` and the full host gate incl. `style-independence` (POL-002, VA-1) | sub-orch reads the headless test: the exit proposal is in the **same** sequence as `exit_fullscreen`, and the window ends at its tiled rect | **Open point 1**: if river misplaces the window on exit, `/consult`. Do not add a special case; it would reverse a design decision (interrupt tier). **Controls**: the toggle edits every occurrence (the other-occurrence test goes red); move-to-context drops marks (the travel test goes red). **VH-1 is the human's**: record it as pending |
| 06 SL-012 seams | sub-orch drafts after the pre-C5 rebase | per branch: if SL-012 PHASE-04 and PHASE-07 have landed, S writes the EX-1 hit and currency tests and the EX-4 swap rows; otherwise none | pi: `hidden-entry` copies `content` and the swap goes through `child-with`, if landed | host gate; VA-1 and VA-2 name the branch taken | O, only if a seam conflict needed resolving at a rebase | The hand-off is skipped because "SL-012 isn't here yet" → EX-2/EX-4 make the backlog item the deliverable. Pointer drag under a zoom that SL-012's design does not settle → `/consult` (EX-1), not code |

## Charter notes for the seat

- **Slice status.** SL-013 is `ready`. Move it to `started` in the workspace
  before C1.
- **Phase sheets.** Each phase runs `/phase-plan` just before it, then
  `/execute`: flip `in_progress`, TDD red/green/**refactor**, end green,
  flip `completed`. A sub-orchestrator reads the test itself, not just a
  keyword hit, and reads a Sonnet-written fixture before trusting its red.
- **VT gate.** Run `doctrine slice verify-vt 13` at the end of each phase,
  in the workspace. UNATTRIBUTABLE or FAIL for a later phase's file is
  expected.
- **Record delta.** Run `doctrine slice record-delta 13` after `completed`.
  After a rebase the range may sweep in foreign commits: use
  `--commit <sha> --force` (SL-012 precedent).
- **Consult points** fire only when they occur:
  - a phase that cannot end green after two attempts;
  - open point 1 failing in the headless test;
  - a rebase conflict in a source file that is not a union of additions;
  - a named function whose shape must change (that returns to `/design`);
  - a test that can pass only by weakening a negative control.

  Every phase depends on the one before, so a parked phase ends the run:
  push a notification and write the morning report.
- **Deferred to reconcile**, not to the run: DEC-149's follow-through (REV
  to ADR-004 §1 and REQ-019; amendment links DEC-137 → DEC-027/REQ-014 and
  DEC-146 → DEC-041/DEC-043; plan.md § Governance follow-through). REQ-015's
  floating half stays open for IMP-053.
- **Halt before audit.** After C5, write the morning report. The next steps
  are the human's: PHASE-05 VH-1 (live, from the workspace build), then
  `/audit SL-013`, then landing after SL-011 and SL-012.

## Open, for the seat to settle at preflight

1. Create the workspace, `direnv allow` it, and run
   `doctrine slice phases 13` in it. Record the base commit.
2. Probe quotient's forms with `cwd` in the workspace. The write form must
   edit a workspace file and run `just test` and `just lint` green. If the
   form refuses the subdirectory, the fix is a `quotient allow` act, which
   is the human's.
3. Host baseline in the workspace: `test`, `lint` (twice; cold cache),
   `integration`, `style-independence`. Record the counts. Note whether
   SL-011's seat is running a gate at the time.
4. `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS`,
   `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` and the permission mode: check
   and log them. SL-011's run logged them unset/unset/auto.
5. SL-012's state: whether its seat has started, and which of its phases
   have landed on `default@-`. Record it for PHASE-06.
6. Charters: 5, as sketched. Opus reviews PHASE-03 only, plus any seam
   conflict at a rebase. To confirm with the human.

## Run progress

(the seat appends one entry per charter)

- **C1 · PHASE-01 · completed** (2026-12-06). Code 9948d249, doctrine 5e826cfa, observation 3293128b. Gate 4667 / 0, lint 0; verify-vt VT-1..3 PASS (run verify-vt *after* record-delta). Controls red: `tree-group` builds `(child window)` 3 fail; collapse via `reitem` 7 fail. Spawns: Sonnet ×1 (sheet, ledger staleness check — 9/9 fingerprints match — and contract tests). pi ≈ $0.13. `record-delta` from the workspace writes to the default workspace's ignored `.doctrine/state/slice/013/` (friction recorded; SL-013-only files, accepted by the seat). Carry: an unchanged edit returns its input `eq` only through `same-members-p` — relevant to `tree-swap-items` (PHASE-06); `tree-set-marks` has no guard against a container child (no caller does it).
- **C2 · PHASE-02 · completed** (2026-12-06). Code 8891a4a5, doctrine 708ac89b. Gate 4774 / 0, lint 0; verify-vt VT-1..5 PASS (VT-4 keyword fix squashed into the code commit; record-delta re-run `--force`). Controls red: show-zoom on first window 10 fail; maximised without `leaf-placement` 3 fail. Spawns: Sonnet ×1 (sheet, ledger — not stale — and contract tests). pi ≈ $0.11. No EX-6/EX-8 split. New: `plan-with` (the one plan copier), `active-leaf`, `zoom-placement`. Carry: when SL-012 PHASE-04 lands, add `area`/`history` to `plan-with` and `content` to `hidden-entry` (keep-every-slot and hidden-copy tests guard it); PHASE-05 hazard — `plan-neighbour` sees only visible placements, so directional focus under a zoom must use the rule plan, not the shown `cell-plan`.
- **Rebase before C3** (seat, 2026-12-06): `jj rebase -b @ -d 'default@-'` onto 3d2abd5a (doctrine backlog commit; brings SL-011 audit/reconcile/close and SL-012 PHASE-02 `6e8a4700`). No conflicts. Host gate on the rebased line: test 4849 / 0, lint 0 (×2), integration 821 / 0, style-independence pass. SL-012 PHASE-04 and PHASE-07 still not landed. SL-013 shas changed by the rebase: PHASE-01 code 1c1f5859, PHASE-02 code 38f1519b.
- **C3 · PHASE-03 · completed** (2026-12-06). Code 775086a6, doctrine 6f2aa341. Gate 4901 / 0, lint 0, integration 821 / 0 (SL-012's rivers running; no failure). verify-vt VT-1..7 PASS (VT-2 docstring keyword fix squashed; record-delta `--force`). Controls red: arrange skips recording 10 fail; zoom-operations on live windows 1 fail; arrange records before sending 2 fail (added after review F-3). Opus review (user ruling): no blocker; F-1..F-7 fixed, F-8/F-9 accepted (F-9: revisit `zoom-inputs` accessors' exports at audit). No existing request-sequence assertion changed; `active-item-seen` in t/cell.lisp now uses real windows. Spawns: Sonnet ×1 (sheet, ledger — not stale — survey, red tests); Opus ×1 (review). pi ≈ $0.07. Carry: PHASE-04's output-removed handler is the second writer of `informed-zoom` and must compare before `wm-outputs` drops the output; tests that arrange symbol trees now fail — use real windows.
- **C4 · PHASE-04 · completed** (2026-12-06; paused across a usage-limit window and resumed by message). Code 595579c7, doctrine 2ee6f051. Gate 4948 / 0, lint 0, integration 821 / 0, style-independence pass, `just perturb client-maximize` pass; full `just perturb` all pass except keymap-root (pointer-headless `held-modifiers-surround-the-body`, ISS-016 — fixed on SL-012's line by 5a96bc77, arrives with the next rebase). verify-vt VT-1..4 PASS; VA-1 (F-14 docstring) recorded. Controls red: comparison after drop 4 fail; maximise ignores policy 3 fail. pi `judgement` review F-1..F-11 fixed (F-4: export `record-lost-fullscreen`, `window-cells` instead of `laid-out-output` — variance vs EX-9's list, for audit), F-12 accepted. Spawns: Sonnet ×1 (sheet, ledger — not stale — red tests). pi ≈ $0.15. Carry: `client-requests` clears every occurrence's mark, user toggles edit only the focused occurrence; handler tests need real proxies (`proxied-window`, `deliver-window-event`); a `let` of `*client-maximize*` does not reach the WM thread in session/headless tests.
- **Rebase before C5** (seat, 2026-12-06): onto 4488696f (`doctrine(SL-012): orchestration — C3 progress`; brings SL-012 PHASE-02..05 incl. PHASE-04 c668dad4 — seam 1 — and ISS-016's fix 5a96bc77). Conflicts from SL-013's PHASE-02 code commit on, in plan.lisp, chrome.lisp, packages.lisp, t/plan.lisp, t/fixtures/plans.lisp (+ packages.lisp at PHASE-03). Resolved by Opus (user ruling: seam conflict at a rebase) as unions, squashed into the existing commits, no design choice needed: `plan` has windows/containers/style/area/history/zoom; `plan-with` copies all; `hidden-entry` copies `content`; `active-leaf` now uses SL-012's `plan-container-entry` (one entry lookup); exports and suites are unions; no test dropped. Gate: test 5123 / 0, lint 0, integration 830 / 0, style-independence pass. New SL-013 shas: PHASE-01 730ee260, PHASE-02 3382de20, PHASE-03 a8cf0bf0, PHASE-04 7f1aab9a. SL-012 PHASE-07 (`tree-swap-items`) **not** landed → PHASE-06 EX-4/EX-2 hand-off backlog item. For PHASE-06 EX-1: the `hidden-entry-keeps-every-slot-but-visible-p` literal has no `:content` (the evaluated-plan hidden-copy test does catch it); `plan-literal`/`plan-from-literal` carry neither area/history/content; inference (untested): `hit-tile` on a shown plan hits only the zoomed window; drag/resize on a zoomed window is a design question → `/consult` per EX-1 if SL-012's design does not settle it.
- **C5 · PHASE-05, PHASE-06 · completed** (2026-12-07). PHASE-05 code 73accd64, doctrine ba88c254: gate 5180 / 0, lint 0, integration 840 / 0, style-independence pass; full `just perturb` passes after the headless test installs its own tree (the `rules` row first failed it); verify-vt VT-1..6 PASS. Headless: exit sends `inform_not_fullscreen`, `exit_fullscreen`, `propose_dimensions` in one sequence and the window returns to its tiled size — open point 1 holds, no consult. Controls red: toggle edits every occurrence 3 fail; move-to-context drops marks 2 fail. VH-1 pending (human). PHASE-06 tests 8ada4138, doctrine 538be0e9: gate 5217 / 0, lint 0; EX-1 branch (SL-012 PHASE-04 landed) — hit-tile / plan-current-p on a shown plan, `hidden-entry` literal guards `content`; mutations red (content 1, visible hidden 12, area 2, history 2). EX-4 branch (PHASE-07 not landed) — hand-off **CHR-020**; drag under a zoom raised as **QUE-009**. Spawns: Sonnet ×2 (PHASE-05 sheet + tests; PHASE-06 seam tests). pi ≈ $0.04. Ids CHR-020 and QUE-009 were minted in this workspace: if the default line mints the same ids first, renumber at landing.
- **Run halted before audit** (seat, 2026-12-07). Next: PHASE-05 VH-1 (human, live, from the workspace build), then `/audit SL-013`, then landing after SL-011 and SL-012.
- **Merge onto SL-012's finished line** (seat, 2026-12-07; user: "merge on top (to main) so I can promote both"). Rebased onto b4d1893c; Opus resolved the seam as unions and completed PHASE-06 EX-4 (b779f7d0: marks survive `tree-swap-items`; 3 red first). CHR-020 resolved. Gate: test 5413 / 0, lint 0, integration 874 / 0, style-independence pass, perturb 16 / 16. Ids CHR-020 / QUE-009 do not collide with the default line. `main` moved to the tip at the user's request.
