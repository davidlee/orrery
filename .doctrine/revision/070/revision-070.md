# REV REV-070 — REQ-012 follows IMP-256: a grid for any number of windows

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

The user's ruling of 2026-12-28 is that a grid does more than two by two. They tried a
prototype and kept it (IMP-256), and core now has the rule `grid`. REQ-012 and PRD-001
still say "2x2", and SPEC-002 does not know the rule.

## Changes

- REQ-012 (modify):
  - title, before: "Grid 2x2 layout"; after: "Grid layout"
  - statement, before: "A grid layout arranges up to four of a container's children in a
    two-by-two grid."
  - statement, after: "A grid layout arranges any number of a container's children in rows
    of equal cells."
  - criteria, before: "One to four windows fill the area as a 2x2 grid (fewer windows take
    the spare cells)." and "The behaviour beyond four windows is defined (see open
    questions) and does not hide windows unreachably."
  - criteria, after:
    1. "The number of columns is the square root of the number of children, rounded up,
       unless a param fixes it. Rows fill from left to right, and a short last row
       stretches to the full width, so four windows give two by two."
    2. "No open window is hidden, whatever the count."
    3. "Minimising a window gives its room to the open windows and moves none of them to
       another row."
- PRD-001 (modify):
  - § Scope, before: "grid 2x2"; after: "grid"
  - OQ-5, added at its end: "**Resolved 2026-12-29 (user; IMP-256), REV-070:** none of
    these. The grid grows by rows and columns, so every open window has a cell."
- SPEC-002 (modify):
  - the responsibility that lists the built-in rules, before: "share-h, share-v,
    master-stack, overlay and tabbed"; after: "share-h, share-v, master-stack, grid,
    overlay, tabbed, accordion and run-h" (the last two were already missing)
  - § Minimised children, the rules that `:bar-height` and `:bar-room` reach, before:
    "`share-v`, `master-stack` and `run-h`"; after: "`share-v`, `master-stack`, `grid` and
    `run-h`"
  - § Minimised children, a row added to the table: "| `grid` | A narrow column with a
    vertical bar in its row. A row with no open child is a bar high, its horizontal bars
    side by side, and the other rows share its height. No child changes row. |"
  - § Rule traits and handlers, the weightless rules, before: "`run-h`, `tabbed`,
    `overlay` and `accordion`"; after: "`run-h`, `grid`, `tabbed`, `overlay` and
    `accordion`"
  - the table of built-in rules, a row added: "| `grid` | Rows of equal cells, filled left
    to right; weights are ignored. A row holds `:columns` children, or, unless that is a
    positive integer, the square root of the count rounded up, minimised children counted.
    A short last row stretches to the full width. A step swaps with the neighbour in the
    row, or with the cell of the next row that the child's centre falls in, the left one on
    a tie; at the grid's edge there is none. A window that leaves a container in a cell
    takes a cell of its own beside it; anything else placed beside a cell divides it. | No
    axis, transparent |"

## Approval

The user approved this wording on 2026-12-29 (reply "yes").
