# IDE-035: Scrolling refinements: animated camera, focus-follows-mouse with an on-screen guard, vertical minimisation

RFC-006 priority 4 — the long list of refinements, none shaped yet:

- **animated camera** — the camera eases instead of teleporting.
  **Delivered 2026-12-17 by SL-037** (from IMP-103, the motion seam).
- **focus-follows-mouse** for a strip — focus moves to the column under the
  pointer, with a guard that a threshold share of the column is on screen
  before it does.
- **vertical minimisation** — a column's stack collapsing in place, within the
  column (neighbours: IMP-117 minimise to bar; the accordion rule).
- anything else that turns up.

## Resolved (2026-12-21, user)

- animated camera: delivered by SL-037.
- vertical minimisation: delivered by SL-036's **fold**, a child of a
  vertically stacked parent collapsing to a bar in its slot (agent's reading of
  SL-036's scope, put to the user).
- focus-follows-mouse with an on-screen guard: moved to IDE-039.
