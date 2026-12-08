# CPT-002: Layout tree: containers with a rule, params and weighted children

A *layout tree* is the structural truth of one cell (ADR-004 §1). It holds
structure, order, weights and rules; it holds no pixels.

```
container = (rule, params, children)
child     = (container | window, weight)
```

- The tree is an immutable value. Every edit is a pure function tree -> tree
  in L1, followed by one `normalise` (ADR-004 §3).
- `normalise` removes empty containers and collapses a single-child
  container whose rule is transparent; the root is never collapsed
  (ADR-004 §4).
- A leaf is always a window: there are no empty frames.
- Containers store no focus pointers. A container's active child is its most
  recently focused descendant, read from the focus history, else its first
  child (ADR-004 §5).
- Because a transparent single-child container cannot exist, "split this
  window, then open the next one beside it" is a pending insertion hint on
  the cell, consumed by the next insert (ADR-004 §4).

## Note (2026-12-08, SL-019 reconcile, REV-024; user reply "approved")

A container's params are one entry per rule it has used, keyed by the rule's name as a keyword. A rule sees only its own entry, so a rule change loses no params (DEC-206, DEC-207).
