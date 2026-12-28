# IMP-256: Grid layout for any number of windows

REQ-012 (grid 2x2, pending) asks for up to four windows, two by two. The user's ruling
(2026-12-28): a grid layout, if there is one, does more than 2x2. No grid rule exists yet.

## Proposed (agreed as the starting point, 2026-12-28)

- Columns: the square root of the window count, rounded up. Rows fill left to right, and a
  short last row stretches to the full width. Four windows give 2x2.
- `:columns` fixes the number of columns.
- Cells are equal, with no resize: a child stores one weight, and a grid needs row
  heights and column widths.

## Path

Prototype as a rule in `~/.config/orrery/init.lisp` first. It has to show whether the
layout is used, and how directional focus and moves, and minimised windows, behave.

- It proves itself: tests, promotion into core, and a revision widening REQ-012.
- It does not: REQ-012 leaves v1.
