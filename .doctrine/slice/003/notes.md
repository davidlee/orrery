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

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: <yyyy-mm-dd> · <PHASE-NN | stage> · <head-commit>

### Produced

### Learned

### Open
