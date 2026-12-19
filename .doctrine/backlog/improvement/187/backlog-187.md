# IMP-187: Fold a tabbed container whose tabs are all minimised, instead of showing an empty pane

When every tab of a tabbed container is minimised, the container keeps its full
share of the layout and shows its tab bar over an empty content pane.

Wanted: the whole container folds, as a minimised child of its parent does. In a
`share-h` parent it becomes a vertical bar, turned 90 degrees like any other
minimised title there, and its siblings take the space.

    now                         wanted (share-h parent)
    +--[a]-[b]--+-----------+   +-+---------------------+
    |           |           |   |a|                     |
    |  (empty)  |  window   |   | |       window        |
    |           |           |   | |                     |
    +-----------+-----------+   +-+---------------------+

## Current behaviour

As decided, not a regression: DEC-316 has rules fold a child that is itself
marked minimised (`minimised-p`), and has `tabbed` hide a minimised tab's
content and keep the tab. Nothing folds the container when its last open tab
goes. `all-minimised-p` (`src/model/tree.lisp`) already answers whether an item
holds windows and none is open.

## For the design

- Derive the fold from the tabs' state, or set the container's own mark?
  Deriving looks simpler: restoring any tab then unfolds the container with no
  second mark to clear. But the parent rules, resize and drag all read
  `minimised-p`, so they would need one shared "is this child folded" test.
- What a press on the folded bar restores: the most recent tab, presumably.
- Whether other rules' containers (accordion, share, overlay) fold the same way
  when nothing in them is open. The request covers tabbed only.
- A tabbed container at the root has no parent to fold into.
