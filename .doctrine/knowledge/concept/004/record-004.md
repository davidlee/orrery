# CPT-004: Plan: the derived geometry of a cell

The *plan* is the geometry derived from a cell's tree, floating boxes and
usable area by one evaluator (ADR-004 §6):

```
plan : window -> (rect, visibility)        one plan per cell
```

The plan is the only published geometry.

- The L2 applier sends river requests from the plan. river never reports
  window positions; the WM authors them (`docs/GLIVER-VS-ARGEN.md` §5.11).
- Directional focus, hit-testing and queries read the plan.
- Gaps, borders and rounding are applied once, in the evaluator.
- Floating windows are outside the tree; the evaluator merges their stored
  boxes into the plan (ADR-004 §7).
- Because a plan is scoped to a cell, there is no global rect-per-window
  index (ADR-005).
