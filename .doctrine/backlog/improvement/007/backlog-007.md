# IMP-007: Arrangement core: layout tree, rules, evaluator and published plan

Implement ADR-004 for a single cell (CPT-001), replacing the spike's
`(count area) → rects` contract in `src/model/layout.lisp`.

In scope:

- The layout tree (CPT-002) as an immutable value, its pure edits (insert,
  remove, reorder, set rule, set weight) and `normalise`.
- Rules (CPT-003): `share`, `overlay`, `master-stack`, with their metadata.
- The evaluator that produces the plan (CPT-004).
- The L2 applier, reading the plan.
- Property tests: `normalise` is idempotent; every window appears exactly
  once; `share` children exactly partition the parent.

Later items, not this one: the `run` rule and camera (scrolling, REQ-013),
the floating layer (REQ-016), and the cell matrix of ADR-005, which IMP-003
(contexts) adds. IMP-003 is ordered after this item.

Open inputs: QUE-005 (client-refused sizes), DEC-017 (resize by keys).
