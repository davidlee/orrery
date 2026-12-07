# Review RV-075 — reconciliation of SL-016

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Mode: conformance. Self-audit (one agent, both roles). Surface reviewed: the
primary working copy at 17fad396 (code through eb705d5f); not a dispatched
slice, so there is no candidate branch.

Pre-reading: handover.md, notes.md § Harvest and § Autonomy log, the PHASE-07
implementation-run entry, plan.toml (PHASE-05..07 criteria),
commitment-ledger.toml variances (C-116, C-134, C-267, C-335), design.md §
"A tile river cannot take" and § "Records to change at reconcile", ADR-003.

Lines of attack:

1. Mechanical evidence: `slice conformance 16`, `slice verify-vt 16`,
   `check gate`, and the host suites in a fresh `nix develop` (integration
   re-run after the keymap-only rebind eb705d5f; perturb for POL-002).
2. The open items the harvest carried to audit: the PHASE-08 VA-1 layering
   flags (ADR-003: L2 steps stay thin), the PHASE-07 VT-4 variance, PHASE-05
   Opus F3, the Super+Alt+v rebind against PHASE-06/EX-5 and VA-1.
3. PHASE-07/EX-5: none of the nine moved expectations was weakened.
4. Governance the design owes at reconcile (§ Records to change), and that
   every brief item names a surface /reconcile writes (plan.toml criteria are
   immutable; selector gaps go through the registry verb).

Invariants held: ADR-003 layering, ADR-004/ADR-005 as the design amends them,
POL-001 (zero warnings), POL-002 (perturb green), STD-001 (tests own their
keys).

## Reconciliation Brief

### Per-slice (direct edit)

- F-1 — selector registry: `doctrine slice selector add 16` a design-target
  selector for `src/wm/seat.lisp` (load-bearing; clears conformance's
  undeclared cell). Mirror: design.md § Code impact gains a `src/wm/seat.lisp`
  row ("`click-focus` docstring: the cell holds the window tiled or floating").
- F-2 — design.md: "Super+Shift+v" → "Super+Alt+v" at § Focus table (:634),
  § Bindings (:714), § Code impact README row (:1632), § Verification (:1782).
  slice-016.md Scope (:62) likewise. plan.toml PHASE-06/EX-5 and VA-1 are NOT
  edited (immutable); they read against variances C-116 and C-134.
- F-3 — design.md § "A tile river cannot take": add that, while the cell's
  plan is empty, toggling a tile to float does nothing (the first box is lifted
  from the plan), so no tile there can float until the unsendable float is
  tiled.
- F-7 — design.md § The integration list: the criterion-4 row reads "a change
  of the layout area (live padding; the headless suite cannot resize an
  output, C-335)" instead of "an output resize".

### Governance/spec (REV)

- F-6 — one REV per design.md § "Records to change at reconcile":
  - ADR-004 § 4: a split hint applies when its target is the cell's tiled
    anchor → REV modify.
  - ADR-004 § 7 and diagram: the cell holds the floating list; the window
    holds the box → REV modify.
  - ADR-005: a cell holds a tree and a floating list; the per-window shared
    box is the stated exception (IMP-094 for per-occurrence) → REV modify.
  - CPT-001: the same as ADR-005 → REV modify.
  - REQ-038: three-part amendment exactly as design.md:1673-1690 (evaluate
    unchanged; new rule-plan statement and criterion; fallback stated apart)
    → REV modify.
  - SPEC-002: the "future work" line naming floating → REV modify.
  - DEC-025, DEC-095, DEC-096, DEC-100 (fit SL-015's refinement, landed
    first), DEC-128, DEC-137, DEC-145: wording per design table → REV / knowledge
    edit, whichever /reconcile prescribes for decision wording.
  - DEC-180..DEC-188: amend each to its refined form (design table) or record
    that the design is the statement — reconcile's call.
- F-2 — DEC-181 choice and consequences: Super+Shift+v → Super+Alt+v.
- Backlog (not REV): IMP-053 → resolved by SL-016; IMP-090 gains a note that
  `focus-other-layer` joins its command list.

## Synthesis

**Verdict.** The implementation matches the locked design. There is no
blocker and no code change. Seven findings are all terminal. Five are
`design-wrong`: canon lags the code or the user's later ruling, and the
Reconciliation Brief carries each one. One is `tolerated` (F-4) and one is
`aligned` (F-5).

**Evidence (2026-12-07, the working copy at 17fad396, code through
eb705d5f, fresh `nix develop`):**

| check | result |
|---|---|
| `doctrine check gate` (test + lint) | 6791 / 0; lint 0 warnings (POL-001) |
| `just integration` (re-run after the Super+Alt+v rebind) | 967 / 0 |
| `just style-independence` | pass |
| `just perturb` (POL-002) | exit 0, 19 / 19 rows pass |
| `doctrine slice verify-vt 16` | 30 / 30 VT pass |
| `doctrine slice conformance 16` | 43 conformant, 0 undelivered, 1 undeclared (F-1) |

**The open items carried from the harvest:**

- The layering flags (F-5): each L2 branch reads one stored fact and calls a
  pure L1 decision, which satisfies ADR-003.
- VT-4 (F-4): the test pins the stacking order through the pure
  `raise-operations`. Other tests cover adoption's focus and render's path.
  The criterion's word "adopted" is not literally exercised, and that is
  accepted.
- PHASE-05 F3 (F-3): the behaviour is intended; the design prose is
  incomplete.
- Super+Alt+v (F-2): the shipped binding and the README agree. PHASE-06/EX-5
  and VA-1 are read against C-116 and C-134 and are satisfied. The design,
  the slice scope and DEC-181 need the new key. The variances say "reconcile
  amends" the plan criteria. That is off-surface, because plan criteria are
  immutable.
- PHASE-07/EX-5: checked against the 6d74fbcb diff. Each `:top`
  expectation moved to an exact `raise-operations` assertion. The
  `render-operations` lists are still compared with `equal`, so the absence
  of `:top` is asserted too. None was weakened.

**Standing risks (from design § What stays open, unchanged by this audit):**
`get_decoration_below` is now exercised in integration but is new protocol
surface. What river draws of a float that overhangs past the output is not
decided. The hit test and river's stack can disagree for overlapping tiles
when a float has the focus.

**Accepted tradeoffs:** F-4, above. The deferred backlog (IMP-097, CHR-022,
CHR-023) does not block the audit.

## Reconciliation Outcome

User agreement: 2026-12-07 ("agreed", on the reconcile proposal).

### Direct edits applied
- F-1: `doctrine slice selector add 16 --intent design-target src/wm/seat.lisp`;
  design.md § Code impact gains the seat.lisp row. Conformance is now 44 / 0 / 0.
- F-2: design.md § Focus table, § Bindings (with the rebind note citing C-116
  and C-134), § Code impact README row, § Verification; slice-016.md Scope:
  Super+Alt+v. plan.toml PHASE-06/EX-5 and VA-1 left as written (immutable).
- F-3: design.md § "A tile river cannot take": an empty plan stops any tile
  in the cell from floating.
- F-7: design.md § The integration list: the criterion-4 row names the live
  padding change (C-335).

### REVs completed
- REV-021 (`reconcile-sl-016`): done. Approved and applied. Four manual
  `modify` rows landed: ADR-004 § 4 and § 7 with its diagram, ADR-005,
  REQ-038 (statement plus two criteria; evaluate's criteria unchanged),
  SPEC-002's future-work line. Covers F-6. Narrative in revision-021.md.

### Outside the REV (same approval; REV-012 precedent)
- CPT-001 body: floating list; leaf-or-floating membership; the shared-box
  exception.
- Dated notes: DEC-025, 095, 096, 100, 128, 137, 145 (widened); DEC-180..188
  (refined forms; DEC-181 also records Super+Alt+v).
- IMP-053 → resolved (done); IMP-090 gains a focus-other-layer note.

### Tolerated / aligned
- F-4 tolerated: the VT-4 "adopted" wording; rationale in the disposition.
- F-5 aligned: the L2 layer dispatches satisfy ADR-003.

Reconcile pass complete. Hand off to /close.
