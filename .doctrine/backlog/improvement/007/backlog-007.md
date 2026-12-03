# IMP-007: Arrangement core: layout tree, rules, evaluator and published plan

Implement ADR-004 for a single cell (CPT-001) with a flat root, replacing
the spike's `(count area) → rects` contract in `src/model/layout.lisp`.
First of two cuts; IMP-009 adds nested containers.

In scope:

- The layout tree (CPT-002) as an immutable, recursive value. Only a flat
  root is built: its children are windows.
- Pure edits: insert, remove, reorder, set rule, set weight; and
  `normalise` for the flat case.
- Rules (CPT-003): `share`, `master-stack`, `overlay`, with their metadata.
- The evaluator that produces the plan (CPT-004), recursive from the start.
- The L2 applier, reading the plan.
- Property tests: `normalise` is idempotent; every window appears exactly
  once; `share` children exactly partition the parent.

Not this item:

- Nested containers, collapse, the insertion hint, directional move: IMP-009.
- The `run` rule and camera (scrolling, REQ-013); the floating layer
  (REQ-016).
- The cell matrix of ADR-005, which IMP-003 (contexts) adds. IMP-003 is
  ordered after this item.

Open inputs: QUE-005 (client-refused sizes), DEC-017 (resize by keys).
