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

## Sketch for the promotion, 2026-12-29 (agreed the same day, with option C)

**Core.** `grid` joins `src/model/builtin-rules.lisp`, its step and beside handlers
`src/model/direction.lisp`, its icon `*layout-icons*`, and its name the exports of
`orrery.model` and `orrery`. The handlers and `:columns` work as in the prototype. Core
ships no key for it, and it stays out of `*rules*` (the `Super+w` cycle).

**Minimised windows**, three options, for five windows:

    A  keep the cell     B  re-form the grid     C  fold inside the row (recommended)
    1   [2]  3           1   3                   1  |2|  3      2 minimised
    4     5              4   5                   4     5
                         [2]

- A: today's behaviour. No room is freed.
- B: the open windows make a smaller grid, the bars go in a band below. Frees the most
  room, but minimising one window moves others to different cells, and the handlers need
  to know two orders.
- C: a grid is rows of `share-h`. A minimised window becomes a narrow column in its row, and
  the row's open windows take its room. A row with nothing open folds to the height of a bar,
  its bars side by side, and the other rows take its height. No window changes row, so the
  handlers do not change. The column count still counts every window. A move towards a bar
  changes places with it, as elsewhere (DEC-402).

C follows DEC-343 (minimising gives room to the open windows) and `share-h`. `grid` then
declares `:collapses` and `:style-params 'bar-params`. `shared-extents` splits by weight and a
grid ignores weights, so its split is factored to serve both, not copied. C was run in a
throwaway image, for five windows with none, one and a whole row minimised, and for four
all minimised: the placements fill the area as described.

**Name clash and restart**, checked in a throwaway image with a stand-in core `grid`:

- `ORRERY-USER` uses `ORRERY`, so a saved `("ORRERY-USER" "GRID")` resolves to core's
  `grid`. Saved grids survive the restart. They are next saved as `("ORRERY.MODEL" "GRID")`.
- The old `grid.lisp` loads over the new core with a redefinition warning and no error. It
  replaces core's function and traits, so the grid behaves as the prototype until the load
  line goes.
- Going back to an older build after that first save: `ORRERY.MODEL::GRID` does not exist
  there, so the grids fall back to the default rule (DEC-194).
- Still to run on the real build: `just check-config`, with the config as it is.

**Governance.** One revision: REQ-012 widened from 2x2 to any number of windows, PRD-001's
OQ-5 (grid with more than four windows) answered, its "grid 2x2" scope line changed, and
`grid` added to SPEC-002's two rule tables and its list of weightless rules.

**Tests**, in `t/rules.lisp` and the direction tests: cells for 1 to 10 windows; `:columns`;
weights ignored; a minimised window in a row, a whole row, and all; steps within and between
rows and off the edge; a window leaving a cell; a saved `ORRERY-USER` grid resolving to core's.
`grid` joins the built-in rules that the property tests cover.

**Order.** Code, tests and revision land; the user promotes; then `grid.lisp`, its load line
and its icon leave the config. The `Super+o g` binding stays.

Size: about 60 lines of source. Still a small task; no slice.

## Built, 2026-12-29

`grid` is in core as sketched. Gate, integration and perturb are green. `just check-config`
passes with the user's config as it is, with the one redefinition warning expected of
`grid.lisp`. `:columns` that is not a positive integer now counts as unset.

Afterwards:

1. Done 2026-12-29: the user approved REV-070, and the specs follow it.
2. Promoted by the user 2026-12-29. A restart is still needed for item 3.
3. Done 2026-12-29: `grid.lisp`, its load line and its icon left the config, and
   `just check-config` passes. The user restarted onto the promoted build, without the
   prototype, and confirmed core's minimise 2026-12-30: "minimise works good".
4. Done 2026-12-30: REQ-012 is active and this item is resolved.
