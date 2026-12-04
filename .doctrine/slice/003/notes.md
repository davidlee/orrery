# Notes SL-003: Arrangement core: flat layout tree, rules, evaluator and plan

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Design triage (2026-12-04, run dr-01a23c23)

- Constraining governance (awaiting user confirmation): ADR-002, ADR-003,
  ADR-004, ADR-005, POL-001; DEC-008 (per-seat MRU focus), DEC-009, DEC-017
  (resize by keys), DEC-019 (rules are plain functions, no hooks), QUE-005
  (plan holds cells; `render` aligns); REQ-001, REQ-008 (criterion 2),
  REQ-009 (side master), REQ-010, REQ-011, REQ-014 (criteria 1, 4), REQ-024;
  CPT-001..004. DEC-018 read: directional focus is a non-goal.
- Open questions: the inquiry map (`doctrine design tree SL-003`).
- Risks:
  - SL-002 is in audit (RV-006), not closed. Its code is merged and is what
    this design reads; an audit finding could still move `src/wm/`.
  - `focus-previous` (SL-002) means MRU-previous. This slice adds
    tree-order next/previous focus: a naming collision to settle.
  - Overlap from client-refused sizes (QUE-005) makes stacking order
    visible; river's render-list order is undefined until nodes are placed.
- Assumptions:
  - river `hide`/`show` are legal in manage and render sequences
    (research, XML 476–501, verified by the research orchestrator).
  - One output, one context: the single cell's area is `wm-area`.
- Shaping facts:
  - river reports sizes, never positions: integration tests must read
    positions from WM-side state.
  - The evaluator needs focus input for `overlay`, so it is not
    `(tree, area) → plan` alone.
  - No property-test library is in use; `t/generator.lisp` is not a
    precedent (scope text is wrong on this).
  - Model band: no hymns key matches this model; none loaded.

## Adversarial review during inquiry (Codex, 2026-12-04, at rev 20)

User-run; three findings, all adjudicated with the user.

| finding | disposition |
|---|---|
| Resize resolved without an answer | Partly right (Codex withdrew the gap after reading CON-001). Limits now explicit: the shrinking side of an edge move stops at 1/20 of the container's extent; a side already below may grow or stay. `overlay` ignores edge moves. The design carries the model in its own section, not only in CON-001. |
| Zero-area tile becomes client-sized (`propose_dimensions` with 0) | Accepted. Leaf step keeps the plan entry and marks it hidden; the applier never proposes a zero dimension. Focus exclusion deferred: RSK-001. |
| Failed evaluation leaves a plan naming destroyed proxies | Accepted. `arrange` empties the plan, then evaluates; on error it warns and leaves it empty. Every render request, `place_top` included, targets a window in the current plan. Test: close + rule failure in one manage sequence, then fix and `refresh`. |

Backlog raised in this design: CHR-003 (glossary), IMP-018
(tree-cycle-weight), IMP-019 (keymap targets with arguments), RSK-001.
Knowledge: CON-001 (pointer actions also available by key).

## Design review pass (RV-007, 2026-12-04)

Codex raised six findings; all are answered, and five are verified. No
further pass is planned: the user judged the design ready to lock after
the verification. A further pass would probe the repairs themselves:
whether any path other than reap destroys a window proxy while a plan is
stored, and whether `sendable-rect-p` covers every number an operation
sends. F-4 is routed `control`: `/plan` must give a phase the criterion on
the RV-007 ledger (test 3 fails with `refresh` stubbed out).

## Plan (2026-12-04)

Eight phases; commitment ledger of 118 rows. Plan reviews RV-008
(commitments) and RV-009 (sequencing), run by fresh Sonnet and Opus
subagents, are concluded with every finding verified. RV-009 F-5 and F-6
were tolerated, with reasons in `plan.md`. The user cleared adding a
property-test library if `for-all` proves costly (variance on C-91).

## Implementation run (2026-12-04, /super-orchestrator seat)

Working plan: `orchestration.md` (charters A–F, worker table, per-phase
pattern, risks, tripwires). Charters point here instead of restating.

Preflight:
- Plan: design locked (dr-01a23c23 rev 39); phase sheets 01–08 materialised.
- quotient probe: skipped. Workers are Anthropic only (user direction):
  `capsule-worker` with a `model` override, Sonnet or Opus per
  orchestration.md; a struggling Sonnet worker is replaced by Opus.
- Background tasks: `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` unset, so spawns
  run in the background and notify. Spawn depth: unset (OK).
- Permission mode: no `defaultMode` in any settings file; the launch mode is
  not visible from here. If it is `default`, child prompts stall the run.
- Baseline (host, 2026-12-04): `direnv exec . just gate` green, lint 0
  warnings (~2 s); `direnv exec . just integration` 120/120 (~9 s).
- Working copy at start: only `AGENTS.md` modified (the user's).

Standing facts:
- **Gates (host):** always wrap in `direnv exec .` (agent shells lack the
  dev env): `just gate` (unit + lint), `just integration`.
- **VCS:** jj, colocated. `jj commit -m "<msg>" <paths…>`, naming paths.
  Never `git stash` / `git checkout`. Never stage `.doctrine/state/`.
- **Other writers:** the user owns `AGENTS.md`; never touch or commit it.
- **Phase boundary:** flipping a phase `in_progress` stamps HEAD. For a
  one-commit phase: `doctrine slice record-delta 3 PHASE-NN --commit <sha>
  --force`, then `doctrine slice verify-vt 3`.
- **Id-allocating verbs** (`backlog new`, …) need
  `DOCTRINE_RESERVATION_FALLBACK=1`.
- **ASDF mtime:** wait > 1 s between editing a source and testing it,
  especially for negative controls.
- **Lint** counts FiveAM test-body and deferred warnings; 0 is trustworthy.
- **Test names:** FiveAM prints names only on failure; confirm a VT's tests
  ran by running them by name (`fiveam:run!`).
- **RV-007 F-4:** raiser acts are the user's; leave F-4 `answered`.
- **VH-1** (PHASE-08 human check) is the user's; leave PHASE-08
  `in_progress`.
- **Property-test library:** `check-it` or `cl-quickcheck` in `flake.nix` is
  cleared if FiveAM `for-all` proves costly (log "decided"). Any other new
  dependency escalates.
- **Deferred, do not touch:** RSK-001; governance text (ADR-004, CPT-002,
  CPT-003, DEC-008, DEC-011, DEC-017, IMP-007, REQ-009) waits for
  reconciliation.

## PHASE-01 verification (charter A, 2026-12-04)

- Commit 6cf23d0aed1b. record-delta recorded; `verify-vt 3`: PHASE-01 VT-1, VT-2, VT-3 PASS.
- Host gates: `just gate` 563/563, lint 0 warnings; `just integration` 120/120 (spike unchanged).
- New tests (suites `geometry`, `rule-form`, `tree`) run by name in the negative controls below.
- Negative controls (function redefined in a loaded image, tests run by name, then restored):
  `collapsible-p` → nil fails the two collapse tests; `sendable-rect-p` without far edges fails
  the far-edge test; `centred-offset` centring a zero size fails the zero-size align test;
  `rule-traits` ignoring the plist fails the read-back test; a flooring `split-weighted` fails
  both exactness tests; `normalise-container` always rebuilding fails the structural-sharing test.
- `rect` negative-size test passes by the struct's type check (pin for PHASE-03/EX-2).
- Workers: Sonnet (red tests), Sonnet (green). Test files untouched after the red step (mtimes).

## PHASE-02 verification (charter A, 2026-12-04)

- Commit 5d9fdf745781. record-delta recorded; `verify-vt 3`: PHASE-02 VT-1 PASS (PHASE-01 VT-1..3 still PASS).
- Host gates: `just gate` 727/727, lint 0 warnings; `just integration` 120/120.
- VA-2 (RV-009 F-1): `t/layout.lisp` (suite now `spike-master-stack`) and the spike integration test
  pass against `spike-master-stack`; `just lint | grep -i master-stack` is empty (no arity warning).
- Negative controls (redefined in a loaded image, tests run by name, restored): `clamp-transfer`
  ignoring the floor fails the clamp and both divider-floor tests; a stack trade that counts the
  master fails the stack-trade and first-stack-window tests; `edge-direction` ignoring the axis
  fails both across-the-axis tests; `overlay` showing every child fails the active-only test;
  `master-stack` deriving the ratio from the master's weight fails the ignored-weight test.
- Workers: Sonnet (red tests), Sonnet (green + helper move). Assertions unchanged after red
  (diffed against a snapshot: only the helper move and `is-form` → `is-tree`).

## PHASE-03 verification (charter B, 2026-12-04)

- Commit 36488f770ad3. record-delta recorded; `verify-vt 3`: PHASE-03 VT-1 PASS (PHASE-01/02 VTs still PASS).
- Host gates: `just gate` 832/832, lint 0 warnings; `just integration` 120/120.
- Suites `evaluation` and `operations` (t/plan.lisp), run by name in the controls below.
- Negative controls (redefined in a loaded image, tests run by name, restored), each failing its
  target tests: leaf step not hiding zero area; leaf step rounding sizes instead of far edges;
  no result validation; `sendable-rect-p` always true; `active-child` always first; `active-child`
  direct items only; `:top` regardless of visibility; propose zero area; rule function cached per
  symbol; hidden not inherited by nested windows; rule called on an empty container; result
  checked lazily while descending. The circular-result test was red (timed out at 2 s) before the fix.
- Review (fresh Opus, read-only): F-1 blocker, the rule was called for an empty container (LOOP
  evaluates every `for x in <form>` at loop start; `(master-stack ())` signalled) — fixed, pinned
  by two tests. F-2 loop shadowing `rect`; F-3 circular result hung `length` (now `list-length`);
  F-4 check-before-descending test could not fail (rewritten); F-5 rounding duplicated
  (`round-rect` in geometry); F-6 `with-rule-functions` helper (restores a global rule); F-7
  helper macros captured names (now functions); F-8 `plan-from-form` moved; F-9 naming — all
  accepted and fixed. F-10 → IMP-020, F-11 → RSK-002 (deferred).
- Workers: Sonnet (red), Sonnet (green), Opus (review), Sonnet (fix red), Sonnet (fix green).
  Test files unchanged by green workers (cmp against snapshots).

## PHASE-04 verification (charter B, 2026-12-04)

- Commit bf10ac026101. record-delta recorded; `verify-vt 3`: PHASE-04 VT-1 PASS (01–03 still PASS).
- Host gates: `just gate` 839/839, lint 0 warnings (`just test` ~1.0 s); `just integration` 120/120.
- Suite `properties` run by name: 7 checks (one per `for-all`, 300 trials each), 0.015 s. FiveAM
  `for-all` is cheap here: no property-test library added, flake.nix unchanged.
- Interesting cases generated (worker's scratch counts, seed 20260101): normalise changes 123/300
  trees; edit sequences re-insert a removed window in 66/300 (empty root) and 120/300 (flat root);
  206 zero-area leaves in the evaluate property; 49 clamped and 17 divider moves of 300 edge moves.
- Negative controls (redefined in a loaded image, run by name, restored), each failing its
  property: normalise deciding collapse before normalising the child; `tree-remove` as identity;
  `tree-insert` duplicating a present window; `evaluate` dropping hidden entries; leaf step rounding
  sizes; `trade-weight` leaking half the transfer to a third child; `clamp-transfer` ignoring the floor.
- No PHASE-01..03 defect found (EX-3 needed no fix).
- Known limits: idempotence cannot catch a `normalise` that does nothing (EX-2 asks only for
  idempotence; PHASE-01 unit tests pin the collapse rules). The partition oracle (`rounded`) is an
  independent copy of `round-rect`, kept as an oracle on purpose.
- Workers: Sonnet (property tests). No review step for this phase (pattern: 03, 05, 07).

## PHASE-05 verification (charter C, 2026-12-04)

- Commit fafde529da20. record-delta recorded; `verify-vt 3`: PHASE-05 VT-1, VT-2, VT-3 PASS (01–04 still PASS).
- Host gates (VA-2): `just gate` 820/820, lint 0 warnings (layer check clean); `just integration` 120/120,
  output shows suite ARRANGEMENT / test SIZES-REACH-CLIENTS; bindings, shutdown and cold-cache unchanged
  and green. Unit count fell from 839 because the spike suite left and `facade-exports-public-api` now
  makes two set-equality checks instead of two per name.
- New unit tests (suite `cell`, 16) and `facade-exports-public-api` run by name: all pass.
- VA-1 (read): `current-cell` is the only reader of the wm's cell slot (`wm-cell` appears only in its
  definition); cell accessors are internal (`cell-%`); `(setf cell-%tree)` only in `edit-tree`,
  `(setf cell-%plan)` only in `cell-remove-windows` and `arrange`. Reap calls `cell-remove-windows`
  before the first `river-node-v1-destroy`. `arrange` contains `error` in `evaluate-or-warn` and returns
  normally, so `send-focus` runs. `arrange`/`render` only map operations (`send-operation`). grep finds
  no `*layout*`, `split-evenly`, `window-rect`, `spike-master-stack` under src/ or t/. `jj diff` over
  src/river, src/session, seat.lisp, bindings.lisp, vendor, justfile, flake.nix: empty.
- Negative controls (redefined in a loaded image, run by name, restored), each failing its target:
  arrange without error containment; arrange keeping the old plan without an area; arrange storing
  without emptying first (non-error condition); adopt reading focus after focusing; `insert-position`
  ignoring focus; `cell-remove-windows` keeping the plan; adopt clearing new-p before adopting; reap
  destroying before removing (unit test `reap-empties-the-plan-before-it-destroys-any-proxy`). Scratch
  probe: real reap shows an empty plan at both destroys; with `cell-remove-windows` a no-op, the plan
  still names the window.
- Review (fresh Opus, read-only): no blocker. F-1 plan not emptied before evaluation (a non-`error`
  condition kept a stale plan); F-2 facade test now exact set equality, retired-name list dropped
  (also satisfies VA-1's grep); F-3 writer exclusivity enforced with internal `cell-%` accessors;
  F-4 reap-order and focus-history unit tests; F-5 adopt clears new-p only after success; F-6
  `primary-focus` derives from `primary-focus-history`; F-7 comment on `*wm*` placement; F-8 `:initarg
  :cell`; F-9 one `in-wm` read, `loop repeat`; F-12 `evaluate-or-warn`, Appliers block — all accepted
  and fixed. F-6 move to seat.lisp → CHR-004; F-11 stale `refresh` docstring → CHR-005 (deferred,
  out-of-bounds files). F-10 (test helper `primary-focus` duplicates the name) left: existing tests.
- Workers: Sonnet (red), Opus (green), Opus (review), Sonnet (fix red), Sonnet (fix green). Test files
  unchanged by green workers (cmp against snapshots).

## PHASE-06 verification (charter D, 2026-12-04)

- Commit 8e5e04fc0e08. record-delta recorded; `verify-vt 3`: PHASE-06 VT-1, VT-2, VT-3 PASS (01–05 still PASS;
  PHASE-07 VT-1 fails as expected: not built yet).
- Host gates (VA-2): `just gate` 946/946, lint 0 warnings (layer check clean); `just integration` 120/120
  (`default-keys` still presses Super+Tab, now `focus-last`). New tests run by name in the controls below.
- VA-1 (read): `*root-keymap*` in src/commands/commands.lisp binds the design table's 17 keys in order;
  unit test `default-keymap-binds-exactly-the-design-table` checks keys via `parse-key` and targets
  (arrow keysyms `Left/Right/Up/Down` and `Ctrl` parse). Unit tests exist and pass for swap (incl. no
  wrap), promote, cycle-layout (wrap, unlisted, nested container, root without focus), set-layout,
  move-edge, all eight grow/shrink, `*resize-step*` (1/20, documented, read at call time), no-focus
  (no seat and empty history), one `edit-tree` per change, overlay focus-next (EX-3, via `arrange`).
  `jj diff` over src/river, src/session, src/wm, vendor, justfile, flake.nix: empty.
- Negative controls (redefined in a loaded image, run by name, restored), each failing its target:
  tree-order focus without wrap; focus by history instead of tree order; grow-right sign flipped;
  grow-up naming :bottom; grow-right ignoring `*resize-step*`; cycle-layout not wrapping;
  cycle-layout keeping an unlisted rule; overlay focus-next a no-op; `active-child` always first;
  commands editing with no focus; cycle-layout always at the root; set-layout making two edits.
- Workers: Sonnet (red), Sonnet (green). Test files unchanged by the green worker (cmp against
  snapshots). Orchestrator refactor: `set-layout`/`cycle-layout` read the focus once, outside the
  `edit-tree` function.

## PHASE-07 verification (charter E, 2026-12-04)

- Commit 69ec22366a25 (t/arrangement.lisp, t/headless.lisp only). record-delta recorded; `verify-vt 3`:
  PHASE-07 VT-1 PASS.
- VA-3 (orchestrator re-run, host): `just gate` 946/946, lint 0 warnings; `just integration` 151/151 in
  ~11.0 s (was 120 in ~9 s); output shows OVERLAY-AND-BACK, LIVE-REDEFINITION, CLOSE-WITH-FAILING-RULE,
  CLOSE-BEFORE-ARRANGE. Worker and reviewer ran integration 4–5 times each more: no flakes.
- VA-1 (read): `check-redefinition-applies` (t/arrangement.lisp), shared by tests 3 and 4's recovery leg,
  computes expected sizes (pure `sizes-under`) after `in-wm-settled`, before the redefinition. Inside
  the window: `with-rule-functions` redefinition, sleep 0.25 s, passive checks (manage count unchanged,
  sizes not yet changed), `(refresh)`, passive `await-observed-sizes`. No in-wm/call-in-wm, press,
  spawn or close; the observer reads under its own lock. `in-wm-settled` waits for the manage sequence
  that ran the last in-wm (and any trailing manage_dirty sequence) to finish, so that sequence's
  `arrange` cannot pick up the new rule.
- EX-6 control (RV-007 F-4), loaded-image swap: `orrery.session:refresh` set to `(lambda () nil)` by
  `(setf fdefinition)`, tests run by name with `fiveam:run!`, restored in unwind-protect (script
  `.doctrine/state/slice/003/phase-07-controls.lisp`, gitignored). Stubbed: `live-redefinition` FAILS
  (10.9 s) and `close-with-failing-rule` FAILS (11.0 s), each only on "after REFRESH the windows never
  reported …" (timeout on the size change). Restored: both pass (1.0 s each). Run three times (worker,
  reviewer, orchestrator), same result. A loaded-image swap is reliable here: tests call `refresh`
  through its symbol, and the session is live in the same image; no source edit needed.
- VA-2, loaded-image swap: `orrery.wm:cell-remove-windows` replaced by a version without the
  plan-emptying step (tree edit only). `close-before-arrange` FAILS ("the stored plan still names W";
  skipped errors include `UNBOUND-SLOT POINTER` from render sending to W's destroyed proxy). Restored:
  passes. Fact: a send to a destroyed proxy is a Lisp error on the WM thread (vendored destroy-proxy
  unbinds `pointer`), not a river disconnect.
- Review (fresh Opus, read-only): no blocker. F-1 VT-1 keyword `skip-event` absent from the test file
  (fixed: docstring); F-2 F-4 premise now checked every run (count/sizes unchanged before refresh);
  F-3 errors during stop now asserted; F-4 tests 4/5 assert the published plan names W before the
  close; F-6 `wm-alive-p` docstring (process death is the witness under `--non-interactive`); F-7
  comments; F-8 `sizes-under` limits documented — all accepted and fixed. F-5 (EX-2 "cycled" vs
  `set-layout`) accepted as a reading, logged. F-9 (observer methods stay defined, gated off by
  `*observer*`; uninterned rule unbound before stop) left: harmless.
- Workers: Opus (helpers + tests), Opus (review), Sonnet (review fixes). Out-of-bounds paths unchanged
  (commit touches t/ only).

## PHASE-08 verification (charter F, 2026-12-04)

- Commit 20f217ae8ba2 (README.md, .doctrine/project-orientation.md only). record-delta recorded;
  `verify-vt 3` all PASS. PHASE-08 left `in_progress`: VH-1 pending (§ PHASE-08 human check).
- VA-1 (read): README layout bullets, REPL example, key comments and file map, and orientation's
  live-editing, policy, architecture and structure lines follow the new model (rule = function named
  by a symbol; tree in the cell). Keys checked against `*root-keymap*` (commands.lisp:131-148);
  defaults against cell.lisp:10-14, commands.lisp:7. The README rule example was run in SBCL
  (3 children in 100x100 → heights 50/25/25; 1 child → full rect). Grep for `*layout*`,
  `split-evenly`, `window-rect` in both files: no match. `focus-previous` appears only in the
  commands row, as tree-order previous.
- VA-1 (frozen paths): `jj diff --from b4394598 --to @ --stat` over src/river/river.lisp,
  src/session/, src/wm/seat.lisp, src/wm/bindings.lisp, vendor/, justfile, flake.nix: 0 files
  changed (b4394598 = preflight, parent of PHASE-01's first code commit). No property-test library
  was added (PHASE-04 kept FiveAM `for-all`).
- VA-2 (orchestrator, host): `just gate` 946/946, lint 0 warnings (lint includes the layer
  check); `just integration` 151/151 in ~11.4 s.
- Worker: Sonnet (docs draft). Orchestrator rewrapped three over-long orientation lines.

## PHASE-08 human check (VH-1, the user's; records EX-2)

Setup. Tick each box, note anything odd beside it, then tell the seat the
result (it records VH-1 and flips PHASE-08 completed).

1. `just nested` (prints `WAYLAND_DISPLAY`, e.g. `wayland-1`).
2. In a SLY REPL from the repo: `(asdf:load-system "orrery")`,
   `(orrery:start :display "wayland-1")`.
3. Three translucent terminals: `(orrery:spawn "foot -o colors.alpha=0.7")`
   three times. The root starts as `master-stack`; `Super+w` cycles
   `master-stack → share-h → share-v → overlay → master-stack`
   (`*layouts*`). Put some text in each terminal (e.g. `ls -l /`).

Checks (EX-2):
- [ ] `master-stack` looks right: terminal 1 left half, 2 and 3 stacked on the right.
- [ ] `Super+w` → `share-h` looks right: three equal columns.
- [ ] `Super+w` → `share-v` looks right: three equal rows.
- [ ] `Super+w` → `overlay`: one terminal fills the area; only the wallpaper shows through it, never another terminal's text.
- [ ] Under `overlay`, `Super+Right` (focus-next) shows the next terminal, still with only wallpaper behind it.
- [ ] `Super+w` back to `master-stack` shows all three again, at the sizes they had before.
- [ ] Edge moves under `master-stack`, focus on the master (`Super+Left`/`Super+Right` move focus): `Super+Ctrl+Right` moves the divider right; `Super+Ctrl+Shift+Right` moves it left; `Super+Ctrl+Left`/`Up`/`Down` do nothing.
- [ ] Edge moves under `master-stack`, focus on stack window 2 (top right): `Super+Ctrl+Left` moves the divider left; `Super+Ctrl+Down` moves the 2|3 border down; `Super+Ctrl+Up` does nothing (no window above).
- [ ] Focus on stack window 3 (bottom right): `Super+Ctrl+Up` moves the 2|3 border up; `Super+Ctrl+Shift+Up` moves it down; `Super+Ctrl+Down` does nothing.
- [ ] Edge moves under `share-h` (`Super+w` once): middle terminal `Super+Ctrl+Left` moves its left edge left, `Super+Ctrl+Right` its right edge right; `Up`/`Down` do nothing. Under `share-v`: `Super+Ctrl+Up`/`Down` move the top/bottom edge; `Left`/`Right` do nothing.
- [ ] Each press moves the edge by the same amount (`*resize-step*` 1/20 of the container); repeated shrinking stops at the floor (1/20 share).
- [ ] Oversized client aligned: shrink a stack terminal until the size is not a multiple of foot's cell grid; the terminal sits aligned in its tile (no overlap into the neighbour), and the focused window draws on top.
- [ ] Other keys: `Super+Shift+Right`/`Left` swap the focused terminal with its neighbour (no wrap); `Super+Shift+Return` promotes it to master; `Super+Tab` returns to the previously focused terminal.

Result: **pass** (user, 2026-12-04). Every check passed. The user first
reported `Super+Shift+Return` as spawning a terminal, then corrected that
on review: it promotes, as specified. Nothing is open from VH-1.

## PHASE-09 verification (2026-12-04)

- Step A (EX-5, EX-6, EX-9, EX-11, EX-12), behaviour-preserving moves and
  renames: checkpoint commit afcbc69b. `just gate` 962/962, lint 0;
  `just integration` 151/151. FiveAM exports `gen-tree`, so the property
  generator became `gen-tree-literal` (not `gen-tree`).
- Step B (EX-1..EX-4, EX-7, EX-8, EX-10, EX-14), each from a red test.
  EX-1..EX-3 by the orchestrator (18 red failures, then green). EX-4's red
  tests by the orchestrator (14 failures); EX-4 green, EX-7, EX-8, EX-10 and
  EX-14 by an Opus subagent. The subagent showed red for EX-8 by renaming the
  new defun (14 failures). It showed EX-14's property can fail with `<`
  flipped to `>` (8 failures), and that the property passes against the old
  definition.
- Choices within scope. The rule slot is `:type symbol`; tree-set-rule also
  calls check-type, so an absent window still refuses a non-symbol rule. The
  container's BOA constructor copies its lists via `&aux`. params-with
  returns PARAMS itself when KEY already holds an EQL VALUE; tree-set-param
  relies on that. The plan's integer check is `sendable-rect` in plan.lisp,
  used by both operation builders. Tests pass ill-typed values through
  variables, so SBCL raises no compile-time type warning (POL-001).
- VA-1 grep: src/ and t/ have none of find-holder, update-holder,
  edge-move-handler, ignore-edge-move, binding-plan, insert-position,
  child-holds-p, tree-contains-p, bare tree-remove, or "layout tree".
  src/model/rules.lisp no longer exists. tree.lisp has no list helper and no
  resize code.
- VA-1 measurement (F-33). A share-h root holds 8 share-v containers of 8
  windows each (64 leaves). `cell-remove-windows` removed the 32 even
  windows, with `orrery.model::normalise` wrapped by `sb-int:encapsulate` to
  count calls. Result: 32 windows left, **normalise called 1 time** (it was
  32 before the refactor, RV-010 F-33).
- VA-2 (host): `just gate` 1011/1011, lint 0 warnings; `just integration`
  151/151. `verify-vt 3`: PHASE-01..07 and PHASE-09 VT-1, 2, 4, 5, 7, 8 PASS.
  VT-3 (t/lists.lisp) and VT-6 (t/reconcile.lisp) showed UNATTRIBUTABLE
  until the phase was completed and its delta recorded; after that, every
  PHASE-09 VT passes. This explains the handover's VT-6 oddity: it was not a
  gate bug. Commits: afcbc69b (step A), f19f882c (step B).
- README file map follows the moves (lists.lisp, resize.lisp,
  builtin-rules.lisp, binding-operations). README and the facade doc string
  say the readers return shared lists. The rest of the README vocabulary is
  PHASE-10/EX-5.

## PHASE-10 verification (2026-12-04)

- EX-1 landed alone first, with no src change: e70e3f68 adds
  `render-sends-each-operation` (t/cell.lisp). Its setup is an overlay root
  over three windows on an 800x600 output at origin (100, 50). It runs
  arrange and render, moves the focus, then runs arrange and render again,
  and compares the whole list of recorded requests each time. It records the
  five rwm requests by rebinding them with with-rule-functions.
- F-1 negative check. A REPL script swaps `orrery.wm::send-operation` in the
  loaded image for a wrapper that drops one operation kind, runs the test,
  and restores the original. Result: unsuppressed PASS; with :show, :hide,
  :position or :top suppressed, FAIL each time.
- The rest of the phase is in b0a12e49. Each EX started from a red test: replan
  4 red (undefined function); `no-seat-has-no-focus` red; the rule renames 12
  red; the thread guard 3 red; the facade exports red ("missing from ORRERY's
  exports").
- Choices within scope:
  - current-seat checks the thread only when `*seat*` is unbound. `*seat*` is
    bound only during a press, which runs on the WM thread.
  - The guard's message is "orrery: WM state read off the WM thread; use
    call-in-wm."
  - The cell defstruct has `(:predicate nil)`.
  - Fixtures: `make-test-wm (&key tree seats focus area)`. SEATS defaults to
    one seat; pass `'()` for none. FOCUS is a list of windows. AREA is
    (x y width height).
  - `sized-output (width height &key x y)`.
  - The command helper is `run-command (wm command &rest arguments)`. It has
    no user yet; PHASE-11 migrates the old tests onto it.
- VA-1 (read and grep): cell-% appears only in cell.lisp; *wm* and
  current-cell are in wm.lisp; src/wm has no notinline; seat-%focus-history
  appears only in seat.lisp; no focused-window or primary-focus remains;
  commands.lisp's header states the WM-thread rule once; packages.lisp has
  test-hook sections; the README example rule uses `orrery:child-weight`.
  src/, t/, README and orientation contain none of *layouts*, set-layout,
  cycle-layout or next-layout.
- VA-2 (host): `just gate` 1023/1023, lint 0; `just integration` 151/151.
  Integration passes with the thread guard on, so it found no off-thread
  reads. `verify-vt 3`: every VT of PHASE-01..10 passes.
- Follow-up candidate: `not-running` and `no-answer` are conditions a REPL
  user meets, yet the facade does not export them.
- PHASE-06/VT-2 and VT-3 `expects` prose still says cycle-layout/set-layout.
  Only the keywords were in EX-10's mandate, so the prose is left for
  reconcile.

## PHASE-11 verification (2026-12-04)

- Implemented by an Opus subagent from the sheet; verified by the
  orchestrator. One commit, 59abe9d9 (t/ only; plan.toml keyword below).
  No src change. Check count 1023 → 1016: duplicated tests folded.
- Choices within scope:
  - `make-test-wm` gains `:plan` (the reap test seeds a stored plan;
    `make-cell` already takes `:plan`, so no src change).
  - Renames: `plan-of` → `evaluated-plan` (builds), `plan-form` →
    `plan-literal` (prints); also `plan-from-form` → `plan-from-literal`,
    its inverse.
  - `with-session (&optional display)`; readers `current-tree` and
    `current-plan` in t/headless.lisp; `inject-keymap-failure` in
    t/arrangement.lisp.
  - Axis helpers `edge-axis` and `split-forms` (expected placements as
    hand-stated fractions of the rect).
  - `current-cell-is-the-wms-one-cell` now checks the cell holds the tree
    the WM was built with, is stable across calls, honours the `*wm*`
    default, and differs between WMs (it could no longer pass its own cell).
- EX-9: PHASE-05/VT-2 keyword `cell-plan` → `current-plan` (id unchanged).
  PHASE-07/VT-1's `skip-event` kept; test 5's docstring is unchanged.
- EX-2 STOP condition not triggered: where share-h and share-v had
  different cases, each table test now runs every case on both axes.
- VA-1 (read and grep). t/ has `(make-instance 'wm` only in
  t/fixtures.lisp; no wm-with-seats, wm-with-cell, wm-on-tree,
  edit-tree-calls or `(documentation` assert. src/commands/commands.lisp:
  each tree command makes one `edit-tree` call around one L1 edit
  (`edit-focused-window` for swap, promote and move-edge, none without a
  focus; `set-rule` for set-rule and cycle-rule). Removed tests and their
  coverage:

  | removed (file) | still covered by |
  |---|---|
  | `tree-commands-edit-the-tree-once` (commands) | call count: dropped per EX-3; the read above |
  | `only-the-rule-commands-edit-the-tree-without-a-focus` (commands) | `commands-without-a-focused-window-leave-the-tree-alone`; `cycle-rule-without-focus-acts-on-the-root`; `set-rule-without-focus-acts-on-the-root` |
  | `default-keymap-binds-exactly-the-design-table` (commands) | `default-keymap-binds-commands-including-every-resize` (exact keys dropped per EX-7) |
  | `resize-step-is-documented-and-defaults-to-a-twentieth` (commands) | `resize-step-defaults-to-a-twentieth` (doc assert dropped per EX-3) |
  | `cell-defaults` doc asserts (cell) | dropped per EX-3; the test stays |
  | share-h/share-v pairs: one-child, even split, weighted split, non-integer, traits, one-child normalise, after/before edge grow, negative delta after/before, across-axis, end-of-container, end windows' inner edges (rules; 25 tests) | the `share-rules-*` table tests and `normalise-collapses-a-one-child-share-rule` (13 tests, both axes each) |
  | `render-centres-a-window-smaller-than-its-rect` (plan) | geometry `align-centres-a-smaller-window`, `align-odd-difference-gives-integers-with-spare-pixel-after` |
  | `render-puts-a-window-larger-than-its-rect-at-the-origin` (plan) | geometry `align-larger-window-sits-at-the-origin`, `align-decides-each-axis-separately` |
  | `render-puts-a-window-that-reported-no-size-at-the-origin` (plan) | geometry `align-zero-size-window-sits-at-the-origin` |

  plan.lisp keeps `render-positions-a-window-where-align-puts-it`.
- VA-2: RV-010's 27 fix-now findings and the exit criteria that settle
  them (evidence: the phase's verification section above and its commits).

  | finding | settled by | evidence |
  |---|---|---|
  | F-1 render applier unwitnessed | PHASE-10/EX-1 | `render-sends-each-operation`; F-1 negative check (PHASE-10 notes); e70e3f68 |
  | F-2 tree/plan mutable | PHASE-09/EX-1 | read-only slots, copying constructors; VT-1 `(setf rect-x)`, VT-2 `constructor-copies`; f19f882c |
  | F-3 plan's one writer | PHASE-10/EX-2 | `replan` (PHASE-10/VT-2); b0a12e49 |
  | F-4 load order, notinline | PHASE-10/EX-3 | VA-1 read (PHASE-10 notes); b0a12e49 |
  | F-5 copy-if-changed four ways | PHASE-09/EX-4 | `replace-children`; VT-4 `returns-its-input`, VT-2 `boundary-swap-returns-its-input`; f19f882c |
  | F-6 resize split | PHASE-09/EX-5, EX-12 | src/model/resize.lisp; VA-1 grep (PHASE-09 notes); afcbc69b |
  | F-8 rational vs integer rects | PHASE-09/EX-2 | VT-5 `non-integer`, VT-7 `align-refuses-a-non-integer-rect`; f19f882c |
  | F-9 "plan" names two things | PHASE-09/EX-9 | `binding-operations` (VT-6); afcbc69b |
  | F-10 vocabulary drift | PHASE-09/EX-9 (L1), PHASE-10/EX-5 (L2/L3) | renames; VA-1 greps both phases; afcbc69b, b0a12e49 |
  | F-11 focused window ×3 | PHASE-10/EX-4 | `seat-focus` of NIL (VT-5); b0a12e49 |
  | F-12 cycle-layout duplicates | PHASE-10/EX-5 | cycle-rule calls set-rule (VT-3); b0a12e49 |
  | F-13 export lists, cell-p | PHASE-10/EX-7 | packages.lisp test-hook sections; VA-1; b0a12e49 |
  | F-14 off-thread state | PHASE-10/EX-6 | thread guard (VT-2 `off-thread`); b0a12e49 |
  | F-15 facade readers | PHASE-10/EX-8 | VT-4 facade exports; b0a12e49 |
  | F-16 scattered fixtures | PHASE-10/EX-11, PHASE-11/EX-1 | t/fixtures.lisp (PHASE-10/VT-6); PHASE-11/VT-1; b0a12e49, 59abe9d9 |
  | F-17 mirrored share tests | PHASE-11/EX-2 | `*share-axes*` (VT-2); 59abe9d9 |
  | F-18 implementation-pinning tests | PHASE-11/EX-3 | VA-1 above; 59abe9d9 |
  | F-20 misplaced helpers | PHASE-09/EX-6 | src/model/lists.lisp, t/lists.lisp (VT-3); afcbc69b |
  | F-23 rebinding POSITION | PHASE-09/EX-7 | `resolve-position`; VT-2 `policy-position`; f19f882c |
  | F-24 repeated docstring tail | PHASE-10/EX-9 | VA-1 read (PHASE-10 notes); b0a12e49 |
  | F-25 arrangement ceremony | PHASE-11/EX-4 | `with-session` optional display, `current-tree`/`current-plan`, `inject-keymap-failure`; 59abe9d9 |
  | F-26 centring tested twice | PHASE-11/EX-5 | one render test; VA-1 table; 59abe9d9 |
  | F-27 helper names | PHASE-11/EX-6 | renames (VT-2 `rule-placements`, `is-edge-move-noop`); 59abe9d9 |
  | F-28 17-binding restatement | PHASE-11/EX-7 | VT-3 `fboundp`; 59abe9d9 |
  | F-30 function-object rule | PHASE-09/EX-3 | VT-2 `rule-must-be-a-symbol`; f19f882c |
  | F-33 re-walking removal | PHASE-09/EX-8 | `tree-remove-windows`; normalise called once for 32 removals (PHASE-09 notes); f19f882c |
  | F-41 property coverage | PHASE-09/EX-10 | VT-4 `tree-set-param`, `nested-edit-root`; f19f882c |

- Gates (orchestrator, host): `just gate` 1016/1016, lint 0 warnings;
  `just integration` 151/151; `verify-vt 3`: 30 PASS, 0 FAIL (every VT of
  PHASE-01..11).

## Autonomy log
<!-- one line per envelope decision: phase · what · why · tier (decided / deferred / escalated) -->
- PHASE-01 · tree-literal helper (EX-6) placed in new file t/tree-literal.lisp (`tree-of` / `tree-form`), test component after `layers` · readable nested trees in tests; EX-6 leaves location open · decided
- PHASE-01 · phase-sheet decisions D1–D14 (rect types; sendable-rect-p rounds edges like the leaf step; align returns (values x y); promote of an only child is a no-op; edits address the holder at any depth) · design leaves these open; within scope · decided
- PHASE-02 · EX-7 rename (spike `master-stack` → `spike-master-stack`, `*layout*`, t/layout.lisp suite renamed `spike-master-stack`, t/spike.lisp) done by the orchestrator as pre-wiring · frees the symbol before workers start; mechanical · decided
- PHASE-02 · `tree-move-edge` converts a float delta with `rational`, and a nil window returns the tree unchanged · mirrors tree-set-weight/param; keeps scope (flag for audit) · decided
- PHASE-02 · edge-move "nothing" paths return the same container/tree (`eq`), and tests assert identity · consistent with PHASE-01 sharing; stricter than VT wording · decided
- PHASE-02 · test helpers `with-rules` / `is-tree` moved to t/tree-literal.lisp (t/rules.lisp loads before t/tree.lisp) · removes a duplicate macro · decided
- PHASE-03 · phase-sheet decisions D1–D14 (area is a rect; plan alist; invalid-placements with a `rule` reader; negative size not wrapped; `size-of` returns (values w h); :show before :position per window; helpers in t/tree-literal.lisp) · design leaves these open; within scope · decided
- PHASE-03 · `round-rect` added to geometry.lisp (PHASE-01 file), shared by `leaf-placement` and `sendable-rect-p` · review F-5: one rounding by contract; adjacent refactor · decided
- PHASE-03 · `with-rule-functions` test helper (t/tree-literal.lisp) restores a global rule's old definition · review F-6; PHASE-07's rule redefinition can reuse it · decided
- PHASE-03 · review F-10 (active-child cost) → IMP-020; F-11 (float :ratio fails master-stack) → RSK-002 · out of phase scope · deferred
- PHASE-04 · generators and `with-fixed-random-state` live in t/properties.lisp (seed `*property-seed*`, 300 trials via `*property-trials*`); FiveAM `for-all` kept, no library added · suite costs 0.015 s · decided
- PHASE-04 · RSK-002 closed obsolete: `tree-set-param` already rationalises a float value · PHASE-03 review F-11's premise was wrong · decided
- PHASE-05 · facade REPL surface (EX-5): rules (`share-h share-v master-stack overlay placement rect` + accessors, `split-weighted rule-traits make-rule-traits`), the cell (`current-cell cell-tree cell-plan edit-tree *layouts* *new-window-position*`), tree edits (`container child tree-windows tree-set-rule tree-set-param`), read-only state (`wm-windows wm-area window-width window-height`); facade test asserts the exact set · design names only removals · decided
- PHASE-05 · `current-cell` takes `&optional (wm *wm*)`, like `current-seat`; `*wm*` defvar moved to cell.lisp (loads first) · REPL and PHASE-06 commands read `*wm*`; contract unchanged (flag for audit) · decided
- PHASE-05 · `adopt-window` (tree edit + focus, no requests) split from `adopt-new-windows` (EX-3 reachability); new-p cleared only after adoption succeeds · review F-5 · decided
- PHASE-05 · cell slots internal (`cell-%`), `cell-tree`/`cell-plan` readers only · enforces EX-1's writer rule at the package boundary (review F-3) · decided
- PHASE-05 · `(declare (notinline seat-focus-history))` in wm.lisp (seat.lisp loads after wm.lisp and may not change) · move → CHR-004 · deferred
- PHASE-05 · stale "redefining the layout" wording in session.lisp `refresh` · out-of-bounds file → CHR-005 · deferred
- PHASE-06 · phase-sheet decisions D1–D13 (focus = current seat's `seat-focus`; tree-order focus with no focus or a focus outside the tree does nothing; resize/swap/promote make no `edit-tree` call without a focus; `next-layout` pure helper; default keymap order) · design leaves these open; within scope · decided
- PHASE-06 · overlay unit test stubs `river-window-v1-propose-dimensions` around `arrange` (proxy-less windows) · `arrange` sends :propose, so symbol windows signal; test-only, restored · decided
- PHASE-06 · README still describes Super+Tab as `focus-previous` · docs belong to PHASE-08/EX-1 · deferred
- PHASE-07 · rule redefinition for a test's extent reuses `with-rule-functions` (t/tree-literal.lisp, loaded by orrery/tests) rather than a new helper in t/headless.lisp · EX-1 "extended not duplicated" · decided
- PHASE-07 · skip helper uses the global `sb-ext:*invoke-debugger-hook*` and `orrery.river::skip-event` (double colon, no export); no `:around` method · river.lisp frozen; an identical-specializer :around would replace river.lisp's · decided
- PHASE-07 · `in-wm-settled` (passive wait for manage quiet, 0.25 s) added before the F-4 window · in-wm's own manage sequence runs `arrange` after the thunk, a race that could let the control pass without refresh; keeps F-4, not in the design's helper list (flag for audit) · decided
- PHASE-07 · test 2 switches with `set-layout 'overlay` / `set-layout 'master-stack`, not `cycle-layout` · EX-2 says "cycled"; set-layout is the direct, deterministic form (review F-5; flag for audit) · decided
- PHASE-07 · EX-6 and VA-2 controls run by loaded-image `fdefinition` swaps against a live headless session, no source edit · tests reach `refresh`/`cell-remove-windows` through their symbols · decided
- PHASE-08 · README Super+Tab now `focus-last`, full default keymap listed (closes the PHASE-06 deferred line) · EX-1 · decided
- PHASE-08 · README rule example sets the rule with `(call-in-wm (lambda () (set-layout 'my-rule)))`; kept the trailing `(refresh)` (redundant, harmless) · set-layout runs on the WM thread · decided
- PHASE-08 · VH-1 checklist spells out per-key edge-move expectations from design § Resize / master-stack-move-edge · EX-2 says "each edge move moves the named edge" · decided

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-04 · slice closed (done); RV-010 concluded; REV-001 done · 6425872c

### Produced

- design.md (9 sections; revised for RV-007 and adopted at run rev 34); RV-007 (design review)
- CON-001; QUE-006; CHR-003; IMP-018; IMP-019; RSK-001
- slice-003.md scope amended; research baseline restamped
- Implementation commits: PHASE-01 6cf23d0a, 02 5d9fdf74, 03 36488f77,
  04 bf10ac02, 05 fafde529, 06 8e5e04fc, 07 69ec2236, 08 20f217ae (docs)
- Backlog raised in the run: IMP-020, CHR-004, CHR-005; RSK-002 (closed obsolete)
- RV-007 F-4 verified by the raiser (5da4478d); VH-1 passed (9ab7b4ba)
- Audit: RV-010 (43 findings; Synthesis + Reconciliation Brief); RV-011 (Codex, merged into RV-010, withdrawn)
- Audit follow-ups: IMP-021..IMP-026, RSK-003
- Plan PHASE-09..11 (a915a35f, revised 82ad4771, IMP-020 folded 67f04bc5);
  commitment-ledger variances for the refactor; plan reviews RV-012
  (commitments) and RV-013 (sequencing), 18 findings, concluded (9250ac03)
- Notes on DEC-008 and IMP-003: `seat-focus-history` is the seam for
  context/output-scoped focus history
- Refactor commits: PHASE-09 afcbc69b (moves/renames), f19f882c (fixes);
  PHASE-10 e70e3f68 (F-1 applier witness), b0a12e49; notes 860e6a0d, 6be5c8eb;
  PHASE-11 59abe9d9 (test structure)
- Close-out: RV-010 verified and concluded (446b00ed); reconcile 99db7529
  (README, bindings comment), 6425872c (design.md, selectors, REV-001,
  knowledge and backlog prose); REV-001 (ADR-004 modified, REQ-009 →
  in-progress); IMP-027 raised; CHR-004, IMP-020, IMP-007 resolved
- t/fixtures.lisp (make-test-wm, sized-output, run-command); t/lists.lisp;
  src/model/{lists,resize,builtin-rules}.lisp

### Learned

- Design-run payload shapes: provenance is an object
  (`{"provenance":"agent-proposed"}`); declare inquiry nodes first and add
  `needs` in a second apply; resolve with a `cp-` checkpoint that `disposes`
  the inquiry.
- Revising a materialised design: edit `design.md`, then
  `doctrine design adopt SL-003 --dry-run --diff` and `adopt --expect <fp>`.
  `design apply` refuses once the file differs from its watermark.
- User conduct: one design question per turn; pure-function tests, thin
  end-to-end tests (both in agent memory).
- Negative controls run best as loaded-image `(setf fdefinition)` swaps,
  tests run by name, restored in `unwind-protect`: no source edits, no
  ASDF mtime races (§ PHASE-0N verification).
- Any `in-wm`/`call-in-wm` requests a manage sequence, so it can mask a
  broken trigger; observe passively (`in-wm-settled`, PHASE-07).
- Audit (RV-010): the slice's weak spots are ownership (plan writers, load
  order, mutable published values) and an untested L2 render applier, not
  layering; blind multi-lens review + execution-based fact-checking refuted
  nothing.
- `doctrine slice verify-vt` gates every phase's keywords (raw substrings,
  comments included): a rename or a moved test turns an earlier VT to FAIL
  unless the same change updates that VT's keywords (ids unchanged).
- FiveAM exports `gen-tree`: a test-package defun of that name violates
  its package lock (hence `gen-tree-literal`).
- `verify-vt` shows UNATTRIBUTABLE for a test file whose phase delta is not
  yet recorded; completing the phase records it (not a gate bug).
- A test that passes an ill-typed constant to a typed constructor or
  function draws an SBCL compile-time WARNING (lint fails): pass it through
  a variable.
- SBCL: a call to a defstruct accessor compiled before its defstruct warns
  ("could not be inlined") even inside one compilation unit, failing
  POL-001's lint; a forward call to a plain defun does not. Hence private
  `seat-%focus-history` + public `seat-focus-history` function.
- Reconcile write surfaces (REV targets, knowledge edit, backlog prose,
  locked-design edits): memory `mem.fact.doctrine.reconcile-write-surfaces`.

### Open

- CHR-005 deferred (src/session/ stays frozen)
- IMP-027 (facade exports `not-running`, `no-answer`)
- PHASE-06/VT-2, VT-3 `expects` prose still says cycle-layout/set-layout
  (append-only criteria; tolerated in RV-010's outcome)
- REQ-009 criterion 1 (master right or centre) unmet; QUE-006; RSK-001;
  RSK-003; IMP-021..IMP-026 (audit follow-ups)
