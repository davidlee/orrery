# DEC-018: Directional focus reads the plan; directional move follows the rule's axis

Two operations, both reading the plan (ADR-004 §6).

*Directional focus.* A pure function

```
(plan, current window, direction) -> window
```

using gliver's algorithm (`docs/GLIVER-VS-ARGEN.md` §5.10): take the candidates
whose centre lies beyond mine in that direction. Prefer those whose near
edge is at or past my far edge (the strict pass); if there are none, accept
diagonal neighbours. Pick the nearest by squared centre distance. Offscreen
plan entries are excluded.

*Directional move.* If the parent's rule declares the matching axis, the
window moves one place within the parent. Otherwise it moves out to the
nearest ancestor whose rule declares that axis, beside the subtree it left
(i3 behaviour). Under a rule with no axis, move is next/previous in order,
ADR-004's stated fallback.

Shapes REQ-014.
