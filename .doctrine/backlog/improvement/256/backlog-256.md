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

## Prototype (built 2026-12-28)

`~/.config/orrery/grid.lisp`, loaded by `init.lisp`; `Super+o g` applies it (user's choice:
a key of its own, not a place in the `Super+w` cycle). It has a rule, a step handler and a
beside handler. Checked in the model for 1 to 10 windows, with `just check-config`, and on a
throwaway river. Not yet used in the live session.

Settled:

- **Moves**: the step handler swaps the window with the cell towards the side. Between rows
  of different lengths, that is the cell its centre faces, the left one on a tie. At the
  grid's edge the window leaves the grid.
- **Out of a cell**: a window moving out of a container inside a cell takes a cell of its own
  beside it. A split still divides the cell.
- **Restart**: the grid, its order and a minimised window came back the same after
  `orrery quit` and a new start. Saved rules are resolved after the init file has loaded, so
  the `orrery-user` package exists by then.
- **No `::` reach** was needed.

Findings:

- **Focus** needs no help within full rows. From a stretched last row, left and right can jump
  to the row above. At the row's end this is the usual diagonal fallback. Inside the row it is
  a defect: with ten windows on a 2:1 area, left from the tenth goes to the sixth and not to
  the ninth beside it, because `plan-neighbour` compares centre distances and gives no
  preference to a window in the same row. Any layout with wide cells under narrow ones can
  show it. A rule cannot correct it: ISS-087.

Open, for use to answer:

- **Minimised windows** keep their cell, with the bar at its top and the rest empty. Sizing
  the grid by its open windows needs `minimised-p`, and bars placed by the rule also need
  `folded-along`, `bar-params` and `bar-extent`. None of these is exported.
- Whether the layout is used at all.

## Trial result, 2026-12-29

The user tried the grid in the live session and keeps it: it is to be promoted into core
(the first branch of § Path), with tests and a revision widening REQ-012. The config copy is
retired then. ISS-087, the focus defect found here, is already fixed. How minimised windows
behave in the grid is still to be settled in the promotion's sketch.
