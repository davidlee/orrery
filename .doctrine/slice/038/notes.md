# Notes: SL-038, floating containers

2026-12-18: the user agreed the sketch, ruled that a selected root floats as one container,
and put the run in the main workspace. Until persistence is done, `just promote` must not
take these commits.

## Step 1: the floating list may hold containers

- `holding-entry` and `holding-tree` in the model answer "which float holds this item" and
  "which tree does it live in"; `floating-entry` still answers "which entry *is* it".
- R7 is `settled-entry`, run on every entry by `edit-floating`. It shares
  `only-child-in-place` with `normalise-child`, which no longer loses a box.
- `folded-away-p` takes the floating list as well as the tree, not the holding tree: the
  mark of a whole float is on its entry, which the holding tree does not show.
- `cell-holds-window-p` is now membership in `cell-windows`, which does not recurse.
- `edit-holding-tree` is the one writer for an edited tree, named as the plan proposed.
- The unit suite takes 9.7 s against a budget of 5 s, with and without this change.

## Step 2: the tree commands act in it

The first question of the run is answered: **selection works across the boundary**, and it
needs no lineage that spans two trees. Every command below `call-with-selection` got the
right tree from `cell-holding-tree`, with no case of its own.

- `grow-*` and `shrink-*` ask no "is this an outer edge": they try the edge inside the
  float, and where no container moves it they stretch the box. A whole float, plain or not,
  has no container, so it is the same rule. One consequence: an inner edge that is at its
  limit moves the box too.
- `selection-in-tree` did change, against `design.md` § 1: a tabbed float with one container
  in it, given a transparent rule, sheds its root, and the selected root is then the new one.
- `group-*` in a float takes neighbours from that float only, so another float that lies
  nearer does not stop it.
- One window of a floating container moved to another context arrives as a tile. Nothing
  rules on it; a container or a run is refused, as agreed.
- `unwrap` gives the children weight 1 at a root, as in the tiles.

## Step 3: float and unfloat

- `toggle-floating` takes the selected items. A moved container stays selected, so a second
  press undoes the first; without that it would pull out the focused window alone (R3).
- The root floats as a copy with a new id; the empty root left behind keeps the old id, its
  rule and its params.
- A container's box is lifted from its own tile (`lifted-item-box`), and a folded one's from
  the window shown beside it, as for a folded window. A container remembers no box.
- `float-window` and `unfloat-window` are now `float-item` and `unfloat-item`.
- Tests whose meaning changed: the three that floated a selected container's windows apart
  now select a run, or check the one container.
