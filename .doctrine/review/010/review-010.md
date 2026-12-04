# Review RV-010 — reconciliation of SL-003

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Subject: SL-003 implementation, main worktree (not dispatched). Code diff
`jj diff --from b4394598 --to 20f217ae -- src t orrery.asd README.md`
(26 files, +3881/−201); per-phase commits listed in the slice handover.

Mode: conformance audit, self-audit (one agent drives raiser and responder).

### Leg 1 — design-quality code review (user direction)

User scoped this leg to simplicity, design, coupling, cohesion and
refactoring opportunities; correctness and design adherence are left to the
tests and legs 2–3. Four blind reviewers (fresh subagents; no access to the
slice design, notes or prior reviews), rubric = the user's code standards
(less code, DRY, no parallel implementations, single responsibility,
compartmentalised state, pure functions, naming, coupling/cohesion):

| raiser label | lens | scope |
|---|---|---|
| cr-model | module cohesion, function size, purity, naming | `src/model/*` |
| cr-wm | layering (ADR-003), state ownership (ADR-002), package surface, command factoring | `src/wm/*`, `src/commands/*`, `packages.lisp`, `orrery.asd` |
| cr-tests | test-code design: helpers, fixtures, `tree-literal`, harness, brittleness | `t/*` |
| cr-cross | duplication, missed reuse, dead code, vocabulary, API surface, dependency shape | whole diff + `src/` |

A fact-checking verifier confirms the factual claims behind each candidate
before it is raised; the orchestrator judges the design calls. Output: raised
findings plus a refactoring map (themes ordered by payoff/cost) in the
synthesis.

### Leg 2 — mechanical conformance

- Frozen paths (`src/river/river.lisp`, `src/session/`, `src/wm/seat.lisp`,
  `src/wm/bindings.lisp`, `vendor/`, `justfile`, `flake.nix`) show no change
  from `b4394598` to `@`.
- `doctrine slice conformance 3`: undeclared `t/commands.lisp`,
  `t/tree-literal.lisp`; undelivered `t/focus-history.lisp`, `t/package.lisp`
  — leads to disposition.
- Gates: `just gate`, `just integration`, `doctrine check gate`.

### Leg 3 — design conformance and reconciliation

Commitment ledger, phase VT criteria, autonomy-log "flag for audit" items
(float delta in `tree-move-edge`; `current-cell &optional (wm *wm*)` and
`*wm*` moved to `cell.lisp`; `in-wm-settled` helper absent from design;
EX-2 "cycled" vs test using `set-layout`), deferred governance wording
(ADR-004, CPT-002/003, DEC-008/011/017, IMP-007, REQ-009) → reconciliation
brief.

## Synthesis

**Overall:** acceptable — revision required before close, by PHASE-09 (refactor).

**What was examined.** Leg 1: a design-quality code review of the slice diff
by four blind Claude reviewers (model modules, WM/commands, test code,
cross-cutting) plus an independent Codex pass (RV-011, merged here and
withdrawn there). Every candidate's factual claims were checked by two
fact-checking passes, by execution where the claim was behavioural; none was
refuted. Leg 2: frozen paths unchanged since `b4394598`; gates green (unit
946/946, lint 0 warnings, integration 151/151, `doctrine check gate` exit 0);
`slice conformance` leads dispositioned (F-38, F-39). Leg 3: all 118
commitments checked against code (116 conformant; design fingerprints
unchanged since extraction), the four autonomy-log audit flags, all VT
criteria PASS.

**Closure story.** The slice delivers what its design committed to. The layer
boundaries hold: L1 (model) is pure, the appliers are thin, no `pkg::` reaches
in src, and the old layout mechanism left no dead code. The weaknesses sit in
*ownership*, not layering:

- the cell's plan has writers in two files (F-3), and the `src/wm` files are
  placed by load order rather than subject (F-4, F-11);
- the "published values" — tree, plan, rects — are mutable by whoever holds
  them, demonstrated by sending a fractional position through `render`
  (F-2, F-8, F-30);
- the L2 render applier has no automated witness — every suite passes with
  show/hide/position/top suppressed (F-1);
- tree sharing has a gap: a boundary swap returns a new root (F-5).

Around these sit cohesion and vocabulary debts (resize code inside
`tree.lisp`; layout vs rule; "plan" for two things; test-only exports) and
test-structure debts (scattered WM fixtures; hand-mirrored axis tests;
call-count tests).

**Dispositions (user accepted the refactoring map, 2026-12-04).**

| route | findings |
|---|---|
| fix-now → SL-003 PHASE-09 | F-1–F-6, F-8–F-18, F-20, F-23–F-28, F-30, F-33, F-41 (27) |
| follow-up → backlog | F-7 IMP-021, F-19 IMP-022, F-29 IMP-023, F-31 IMP-024, F-32 IMP-025, F-21/F-22 IMP-026, F-42 RSK-003 |
| design-wrong → brief below | F-35, F-36, F-38, F-39, F-40, F-43 |
| aligned / tolerated | F-34 aligned; F-37 tolerated (cycle-layout unit-tested; plan criterion immutable) |

PHASE-09 also closes CHR-004 (via F-4) and IMP-020 (via F-33).

**Standing risks.** RSK-003 (runaway recursive rule escapes containment);
IMP-025 (reap across cells) must land with the contexts × outputs matrix;
RSK-001 and QUE-006 remain deferred by user decision.

**Good, earning no raise.** Rules as pure `(children params rect active)`
functions with exact rationals until one rounding step; weights on the child
position, so swaps keep them; one `clamp-transfer` for sibling weights and the
master-stack divider; `edit-tree` as the single tree writer; the tree-literal
notation making most tests one line of data in and data out; a skinny,
carefully reasoned integration layer (the F-4 passive observer).

**Haiku.**

> Layers stand apart;
> who owns the plan, who may write —
> the seams are in `wm`.

## Reconciliation Brief

Written before PHASE-09; entries marked *(after PHASE-09)* take their final
wording from what PHASE-09 lands.

### Per-slice (direct edit)

- F-38 — **selector registry:** `doctrine slice selector add` `t/commands.lisp`
  and `t/tree-literal.lisp` as `design-target`. Mirror: design.md § Code impact
  gains their rows (command unit tests; tree/plan literal notation and shared
  test macros).
- F-39 — **selector registry:** `doctrine slice selector rm`
  `t/focus-history.lisp` and `t/package.lisp`. Mirror: § Code impact drops
  them; tree-order focus tests live in `t/seat.lisp`.
- F-35 — design.md § Cell: signature `(current-cell &optional (wm *wm*))`, the
  default used by commands and the REPL; note the WM-thread guard added by
  F-14 *(after PHASE-09)*.
- F-36 — design.md § Test strategy (helpers): add `in-wm-settled` and why
  (in-wm's own manage sequence arranges after the thunk, racing the RV-007 F-4
  window).
- F-40 — design.md § Cell: replace "current-cell changes how a cell is found
  and nothing else changes" with: choosing the command cell and cleaning a
  closed window out of every cell that holds it are separate concerns; the
  second is IMP-025.
- *(after PHASE-09)* design.md § Cell and § Code impact follow PHASE-09's
  landed shape: one plan writer in `cell.lisp` (F-3); `*wm*`/`current-cell`
  in `wm.lisp` and focus lookups in `seat.lisp` (F-4, F-11); any renames from
  F-9/F-10 (`binding-plan`, `*layouts*`/`set-layout`/`cycle-layout`, holder);
  read-only rects and owned children lists (F-2); new files (resize module,
  test fixtures) and asd load order.

### Governance/spec (REV)

- F-43 — ADR-004: "node" → "container"; the rule's Lisp signature
  `(children params rect active)`, the traits and the rounding rule; drop the
  "client-refused sizes unsettled" note (QUE-005 answered) → REV modify.
- F-43 — CPT-002, CPT-003: same vocabulary and signature changes → REV modify.
- F-43 — DEC-017: key resize is an edge move; cite CON-001 → REV modify.
- F-43 — DEC-011: the default keymap grows (17 bindings; Super+Tab is
  `focus-last`) → REV modify.
- F-43 — DEC-008: the active child reads the primary seat's focus history →
  REV modify.
- F-43 — IMP-007: open inputs settled; delivered by SL-003 → REV / status
  resolved at close.
- F-43 — REQ-009: criterion 3 met by `*new-window-position*`; criterion 1 met
  for a left master only → REV status/coverage note.
- *(after PHASE-09, if F-10 renames land)* README and any governance text that
  names `set-layout`/`cycle-layout`/`*layouts*` follows the new names.

## Reconciliation Outcome

User agreement: "agreed" (2026-12-04), to the drafted package below.

### Direct edits applied
- design.md (edited directly; the run is locked, so no adopt): § Cell gives
  `(current-cell &optional (wm *wm*))` and its WM-thread guard (F-35, F-14),
  the plan's writers `replan` and `cell-remove-windows` (F-3), `*wm*` in
  wm.lisp (F-4), and command-cell choice vs closed-window cleanup as
  separate concerns, the second IMP-025 (F-40). § Test helpers gains
  `in-wm-settled` (F-36). Names follow PHASE-09/10 (F-9, F-10, F-12, F-20,
  F-33); § Code impact gains lists/builtin-rules/resize, seat and bindings,
  the fixtures and tree-literal test files, and the load order (F-6, F-16).
- Selector registry (F-38, F-39): 13 design-target selectors added for the
  files PHASE-01..11 changed; t/focus-history.lisp and t/package.lisp
  removed. `slice conformance 3`: 38 conformant, 0 undelivered; one
  undeclared, plan.toml (the phases' own keyword edits, by mandate).
- README.md ("the default keys"); src/wm/bindings.lisp header comment
  (`BINDING-OPERATIONS`). Commit 99db7529.

### REVs completed
- REV-001 (`reconcile-sl-003`): done. ADR-004 modified (container
  vocabulary, rule signature, traits, rounding; client-refused note
  rewritten: settled by QUE-005, minimum-size hints left to IMP-010);
  REQ-009 pending → in-progress (criterion 1 left master only) (F-43).

### Knowledge and backlog (not REV targets)
- `knowledge edit`: CPT-002, CPT-003, DEC-017, DEC-011 (also its open
  key-syntax question, settled by DEC-012), DEC-008 (F-43).
- Backlog prose: IMP-007, IMP-017, IMP-019, CHR-003. CHR-004, IMP-020 and
  IMP-007 are resolved at /close.

### Tolerated
- PHASE-06/VT-2 and VT-3 `expects` prose still says cycle-layout and
  set-layout. Plan criteria are append-only; the keywords are current and
  the VTs pass.
