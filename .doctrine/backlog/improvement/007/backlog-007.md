# IMP-007: Arrangement core: layout tree, rules, evaluator and published plan

Implement ADR-004 for a single cell (CPT-001) with a flat root, replacing
the spike's `(count area) → rects` contract in `src/model/layout.lisp`.
First of two cuts; IMP-009 adds nested containers.

In scope:

- The layout tree (CPT-002) as an immutable, recursive value. Only a flat
  root is built: its children are windows.
- Pure edits: insert, remove, reorder, set rule, set weight; and
  `normalise` for the flat case.
- Rules (CPT-003): `share-h`, `share-v`, `master-stack`, `overlay`, with
  their traits.
- The evaluator that produces the plan (CPT-004), recursive from the start.
- The L2 applier, reading the plan.
- Property tests: `normalise` is idempotent; every window appears exactly
  once; `share-h` and `share-v` children exactly partition the parent.

Not this item:

- Nested containers, collapse, the insertion hint, directional move: IMP-009.
- The `run` rule and camera (scrolling, REQ-013); the floating layer
  (REQ-016).
- The cell matrix of ADR-005, which IMP-003 (contexts) adds. IMP-003 is
  ordered after this item.

Inputs settled: QUE-005 (answered), DEC-017 / CON-001 (resize is an edge
move). Delivered by SL-003.
