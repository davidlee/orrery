## The chokepoint

Exactly one function writes a cell's tree:

    edited-tree (cell function) = (stamp-ids (funcall function (cell-%tree cell)) minter)
    edit-tree   (cell function) = (setf (cell-%tree cell) (edited-tree cell function))
    store-edited-trees            writes two cells' trees, and nothing that can signal between them

`src/wm/cell.lisp`. The tree is never mutated in place: there is no `setf` on
children anywhere under `src/model` or `src/wm`, and edits rebuild through
`replace-children` (`src/model/tree.lisp`). So there are two single places a
structural concern can be added: the tree writer, and the constructor that
replaces children.

## The ceiling is each edit function's return, not the boundary

Corrected 2026-12-09 (RFC-004 T9 audit, ISS-029). An earlier version of this
memory said the boundary destroys an edit's account. It does not: `edit-tree`
keeps the primary value, and nothing was being offered beside it.

What the code does now:

- A second value crosses the boundary in a closure.
  `edit-through-seat-selection` (`src/commands/commands.lisp`) captures the
  kept selection and a result, and returns the result.
- `tree-move` returns `(values tree stop)` and `move` returns the stop through
  that route. No change to `edit-tree` was needed.
- The route is per caller. `edit-focused-window`, `edit-command-container` and
  the direct `edit-tree` callers under `src/wm` carry no second value.

What still holds: an explanation cannot say what the value does not, so an
operation must return its account before anything can record it. That is now
work per operation, not a redesign that gates observability.

## Status of this fact

This describes the code and the near-term cost of change (user ruling,
2026-12-09). It is not a decision about the ideal shape. Whether the boundary
itself should carry an account for every caller is open; revisit when a second
operation returns one.
