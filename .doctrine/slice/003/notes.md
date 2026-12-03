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

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-04 · design locked · b89a6947

### Produced

- design.md (9 sections; revised for RV-007 and adopted at run rev 34); RV-007 (design review)
- CON-001; QUE-006; CHR-003; IMP-018; IMP-019; RSK-001
- slice-003.md scope amended; research baseline restamped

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

### Open

- RV-007 F-4 (`control`): transcribed onto PHASE-07 (EN-2, EX-3, EX-4,
  EX-6, VA-1) and ledger row C-117; awaits the raiser's verify
  (`doctrine review show RV-007 -f F-4`)
- QUE-006; RSK-001
- Governance wording deferred to reconciliation: design § Code impact →
  Governance
