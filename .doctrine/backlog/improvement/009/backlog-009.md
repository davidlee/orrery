# IMP-009: Nested containers: tree edits, collapse, insertion hint and directional move

Stub. Second cut of ADR-004, after IMP-007 delivers the flat-root tree,
rules, evaluator and plan. Delivers REQ-025.

Likely scope:

- Tree edits that create and cross containers: split a window into a new
  container, move a window into a neighbouring container, move it out to
  the level above.
- `normalise` in full: prune empty containers; collapse a single-child
  container whose rule is transparent; keep one that is not (a one-tab
  `overlay`).
- The pending insertion hint on the cell (ADR-004 §4).
- Directional move by the rule's axis (DEC-018).
- Property tests over random edit sequences: canonical form holds, every
  window appears exactly once.

Open before slicing: whether directional focus (DEC-018, a pure function of
the plan) lands here or with IMP-007's follow-ups; it does not need nesting.
