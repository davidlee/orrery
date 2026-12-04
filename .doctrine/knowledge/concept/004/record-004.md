# CPT-004: Plan: the derived geometry of a cell

The *plan* is the geometry derived from a cell's tree, floating boxes and
usable area, under the style, by one evaluator (ADR-004 §6):

```
plan = windows      window -> (rect, visibility), in tree order
       containers   one container entry per container with children:
                    container, rect, reserve or nil, visibility, active child
       style        the style the plan was evaluated with
                                                    one plan per cell
```

The plan is the only published geometry.

- The L2 applier sends river requests from the stored plan, its only
  production reader. river never reports window positions; the WM authors
  them (`docs/GLIVER-VS-ARGEN.md` §5.11).
- Window chrome (rings and tab bars) is derived from the stored plan alone,
  with the style read from the plan (DEC-041).
- Directional focus and group evaluate a fresh plan from the same inputs on
  demand (DEC-032).
- Padding, gaps, reserved ring widths, reserves and rounding are applied
  once, in the evaluator.
- A container entry's container is not an identity across plans (DEC-035).
- Floating windows are outside the tree; the evaluator merges their stored
  boxes into the plan (ADR-004 §7).
- Because a plan is scoped to a cell, there is no global rect-per-window
  index (ADR-005).

Amended 2026-12-05 (SL-005 reconcile, RV-026 F-7, REV-005): the plan's
three parts, the style, chrome; directional focus reads a fresh plan
(SL-004 drift).
