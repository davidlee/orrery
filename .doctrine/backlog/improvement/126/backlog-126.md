# IMP-126: Properties: there-and-back relations over generated trees, lifted from the example tests

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-09 from RFC-004 T7, which closed on this item among others.
Ranked below IMP-125: it restates what examples already cover.

## Why

There-and-back relations are tested by example and not over generated trees:

- `tree-move-the-same-hop-again-undoes-it` and
  `moving-the-wrapped-item-back-is-an-ordinary-move` (`t/direction.lisp`)
- `a-drag-past-the-minimum-share-and-back-restores-the-start-tree`
  (`t/drag.lisp`)
- `float-window-moves-a-tile-with-its-marks-to-the-floats-and-unfloat-window-moves-it-back`
  (`t/cell.lisp`)

`t/properties.lisp` holds 46 tests; none states such a relation.

## Sketch (not agreed)

- Pick the relations that hold in general and say where they do not. A move
  and its opposite is not always the identity: a wrap leaves a wrapper root
  (IMP-120's second trial), and an entry policy can land a window elsewhere.
  The property is worth as much as its stated exceptions.
- Candidates: mirror twice; rotate as many times as there are children; swap
  next then swap previous; float then unfloat (DEC-183's placement policy
  decides whether it returns to its place); wrap then unwrap (IMP-121).
