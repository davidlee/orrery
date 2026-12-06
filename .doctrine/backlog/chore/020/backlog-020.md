# CHR-020: tree-swap-items must rebuild through child-with; marks-survive table gains the two swap rows (SL-013 hand-off to SL-012)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

SL-013 (fullscreen and maximised marks) stores per-occurrence mode marks on
each window's `child` (`child-marks`). Its rule (SL-013 PHASE-01/EX-3):
`child-with` is the one copying constructor, and every site that rebuilds an
existing child goes through it, so a tree edit never drops a window's marks.

SL-012's swap edit, `tree-swap-items` (SL-012 PHASE-07; the name is settled by
DEC-124), had not landed when SL-013 PHASE-06 ran, so SL-013 hands the
obligation to SL-012 (SL-013 PHASE-06 EX-2/EX-4):

1. `tree-swap-items` rebuilds children only through `child-with`: each
   window's child keeps its marks and takes the weight of its new place.
   A swap that builds `(child item weight)` silently drops the marks, and
   SL-012's own tests will not catch it.
2. The marks-survive table in `t/tree.lisp` (SL-013 PHASE-01/EX-7) gains two
   rows: two windows swapped across containers, and a container swapped with
   a sibling. Each row checks every window keeps its marks.
3. An unchanged swap returning its input `eq` rests on `same-members-p` being
   element-wise `eq` (SL-013 PHASE-01 review note).

Whichever slice lands second does this; SL-012 is expected to land second.

## Resolution (2026-12-07)

SL-013 landed second after all (rebased onto SL-012's finished line, b4d1893c), so SL-013 did this itself in b779f7d0 (PHASE-06/EX-4). Items 1 and 2: the two rows went red first (3 fail: swapped windows took each other's marks; a window swapped with a container lost its marks — `replant` keeps the old place's marks via `reitem`). Fix: `replant-child`; `tree-swap-items` builds each moved child as `(child-with mover :weight (child-weight place))`. Item 3: an `eq` swap (A is B, absent, root, nested) returns TREE itself by its guard; no further change.
