# Notes SL-019: Centred master-stack: left/right/centre columns by :left-max, with rule-owned params

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Design review

Further review pass (written 2026-12-07, after RV-081 and its pi verification):
none needed before planning. RV-081 found test-oracle and rounding defects,
not mechanism defects; all three are repaired and verified, and two pi
verify threads (seam check, stale-text sweep) cleared the repairs. What a
further pass would probe, deferred to plan review: whether the property
generators actually reach centred layouts and hops at a useful rate (the
design makes zero a failure but sets no rate), and the per-column floor
oracle in t/properties.lisp once written. Codex was out of quota; no Codex
final verify ran.

## Implementation run

Seat: `/super-orchestrator`, started 2026-12-08. Phases in order 01, 02,
03, 06, 04, 05; charters C1=01, C2=02, C3=03, C4=06, C5=04+05. Sketch:
`orchestration.md` (rulings, per-phase tiering, parking). Authority:
design.md (locked, rev 68) > plan.toml > the sketch.

**Where.** jj workspace `.worktrees/sl-019` (`sl-019@`), base `86241921`
(`kqqsvmmq`, the line's tip after RV-085's fixes landed as `cb7bae89`).
`.envrc` copied and allowed; direnv's `CL_SOURCE_REGISTRY` names the
workspace, and the `justfile` exports it to its own directory anyway, so
jail runs compile the workspace too. Code: `jj commit <paths> -m …` in the
workspace, explicit paths only. Doctrine verbs run in the main copy, except
`slice verify-vt 19` and `slice phases 19` (workspace, `-p .`).

**Main copy is not ours.** At preflight it held other sessions' uncommitted
work (SL-017 reconcile: REV-023, slice-017 design/ledger, several DECs,
specs, ADR-002; backlogs 024/025/099; `flake.nix`, `scripts/promote`,
`AGENTS.md`). Never commit, revert or gate those. The workspace was clean.

**Host gate** (from the workspace root, fresh shell):
`nix develop -c just gate` and `nix develop -c just perturb`. Baseline at
`86241921`: unit 8249/8249, lint 0 warnings, perturb all pass. No
integration run unless a phase touches `t/*-headless.lisp`.

**quotient** (probe 2026-12-08, `implement` form, `cwd` = workspace):
accepted; root writable; `sbcl`, `just`, `shellcheck`, guarded `git`
present; `jj`, `nix`, `direnv` absent. `just test` 8249/8249 and `just
lint` 0 warnings, both equal to the host: no sandbox-only failures, no form
change. The sub-orchestrator runs jj diffs and commits. Never run a host
gate and a jail compile at once in this tree (shared
`~/.cache/common-lisp`).

**Env.** `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` and
`CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` unset: spawns run in the background
(parents are woken by notification); Sonnet/Opus available to charters.
Permission mode: auto.

**Codex** (user ruling): one review, at most two, spent by the seat; planned
for PHASE-03 (strong tier, `gpt-6.2-sol`). Models listed 2026-12-08: tiers
current.

### Runs, PHASE-01 (C1)

- Sonnet (capsule-worker): red tests, 14 tests / 19 failing checks, all for the intended reasons (undefined names, flat literal, format 1). One test (`a-rules-entry-survives-save-and-restore-under-its-key`) green before code: a regression guard, since the flat codec carried a nested plist as plain data.
- pi implement, code: 54 req, $0.105; all new tests green, 38 old flat-params checks red as expected. Moved the accessors to tree.lisp (logged below).
- pi implement, migration: 41 req, $0.064; 8282/0, lint 0. Duplicated the `(list (rule-params-key …) …)` wrap in `marked-keeping-id`; C1 replaced it with `container-with-rule-params`.
- pi judgement, VA-1: 10 req, $0.014; PASS on all three items.
- Controls (shown red, restored, 8282/0 after): `rule-params` answers the whole params → `a-rule-sees-only-its-own-params` red; `tree-form` prints `container-params` → `tree-form-inverts-tree-of` red; format left at 1 → `a-file-of-the-previous-format-is-not-the-current-one` and the refusal test red.
- Verbs: `doctrine slice record-delta 19 PHASE-01 --commit <sha> --force` (main copy; the phase id is a required positional, which the sketch omitted); `doctrine slice verify-vt 19 -p .` (workspace) attributes only after record-delta: before it, every VT was UNATTRIBUTABLE.
- Perturb: the first run after the migration reported failures that were not captured. Three reruns, including the final one, were 19/19 pass with exit 0. Possible flake; watch for it.

### Runs, PHASE-02 (C2)

- Sonnet (capsule-worker; reason: transcription of the design's tables and the two worked rounding figures, and oracle precision): columns fixture `columns` (t/fixtures/rules.lisp), the thirteen rows in t/rules.lisp and t/plan.lisp, EX-6's oracles in t/properties.lisp plus a standing test `the-floor-oracle-rejects-a-shrink-from-the-floor`. Red: 8563 checks, 130 failing, all for intended reasons (undefined `left-count`/`master-columns`; placement still master-left; edge answers from today's c = 1 logic). Green before code: regression guards only (default layout, lone master, non-cap values, under-floor shrink, empty-column edge) and the oracle self-test. Both worked figures transcribed verbatim (26/50/25; 50/168/52 at 67½), and reproduced by hand.
- pi implement, code: 22 req, $0.041; first pass green, 8590/0, lint 0. `move-divider` now takes a signed column factor instead of an edge.
- pi judgement, review vs the design's tables: 31 req, $0.054; PASS on all four items (tables, clamp incl. a c = 1 equivalence proof against `clamp-transfer`, default unchanged, every row has a test that fails if wrong). Two minors adopted (master's edge read as `case`, the two column branches share one local function); test helper `ratio-form` renamed `centred-form`. Nits not adopted: `divider-shares` answers (1) for an empty master-stack (unreachable); `random-params` gains `:left-max` only in PHASE-06 (by plan).
- pi implement, refactor: 9 req, $0.005; 8590/0, lint 0.
- Controls (shown red, restored): VA-1 — old `below-floor-p` (old > m and new < m) restored: 3 checks red in `the-floor-oracle-rejects-a-shrink-from-the-floor` (shrink from exactly the floor, shrink from under it, one share of several); the new predicate passes them. Default unchanged — `master-columns` reading an absent `:left-max` as 1: 40 checks red, across the existing master-stack placement and edge tests and `evaluate-gives-the-same-plan-on-every-named-tree`.
- Existing tests: `jj diff --stat` shows t/rules.lisp, t/plan.lisp and t/fixtures/rules.lisp purely additive; deletions only in t/properties.lisp's oracle functions (EX-6).
- Gate (fresh `nix develop`, workspace): 8590/8590, lint 0; perturb 19/19, exit 0 (output captured; no flake this time). Unit suite 5.2–5.5 s (CHR-027, advisory).
- verify-vt: VT-1, VT-3 PASS; VT-2 failed on keyword `:left-max` (the fixture carries it), fixed in plan.toml (below), then PASS.

## Autonomy log

<!-- one line per envelope decision: phase · what · why · tier (decided / deferred / escalated) -->
- PHASE-01 · the three entry accessors (rule-params-key, rule-params, container-with-rule-params) live in src/model/tree.lisp beside the params type, not src/model/rule.lisp as design § Interface and EX-2 say · rule.lisp compiles before tree.lisp (tree.lisp needs rule-traits' struct accessors inline), and calling container's struct accessors ahead of its defstruct draws SBCL's not-inlined style warning (POL-001); still the only code that knows the entry layout · decided; flag for audit/reconcile (design wording)
- PHASE-01 · `tree-set-rule-keeps-params-children-and-weights` and `tree-set-rule-addresses-the-root-…` now assert that `container-params` is unchanged across the switch instead of reading it via `tree-form` · `tree-form` prints only the current rule's entry (EX-5), so the old check could no longer see params a switch keeps; each test still makes its original point · decided
- PHASE-01 · t/fixtures/saver.lisp left unchanged (ledger variance on C-57) · the tree literal already wraps the function-valued param inside an entry · decided
- PHASE-02 · plan.toml PHASE-02/VT-2 keywords `[":left-max"]` → `["columns", "centred-columns"]` · the t/plan.lisp tests build their trees through the columns fixture (EX-4), so `:left-max` never appears literally; per the sketch, VT keywords are fixed in plan.toml · decided
- PHASE-02 · `move-divider (container factor delta)` replaces `(container edge delta)`: the signed number of side columns · the design fixes the formula, not the signature; the edge-to-sign mapping lives in `master-stack-move-edge` · decided

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: <yyyy-mm-dd> · <PHASE-NN | stage> · <head-commit>

### Produced

### Learned

### Open
