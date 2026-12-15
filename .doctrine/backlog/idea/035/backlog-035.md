# IDE-035: Scrolling refinements: animated camera, focus-follows-mouse with an on-screen guard, vertical minimisation

RFC-006 priority 4 — the long list of refinements, none shaped yet:

- **animated camera** — the camera eases instead of teleporting. IMP-103 is the
  motion seam and names camera scroll as its highest-value first target.
- **focus-follows-mouse** for a strip — focus moves to the column under the
  pointer, with a guard that a threshold share of the column is on screen
  before it does.
- **vertical minimisation** — a column's stack collapsing in place, within the
  column (neighbours: IMP-117 minimise to bar; the accordion rule).
- anything else that turns up.
