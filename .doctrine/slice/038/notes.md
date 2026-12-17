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

## Step 4: draw it (`90dfc5b1`)

The second question has a first answer: **drawing each floating container as a picture of
its own works in the model**. `plan-pictures` splits the plan, and `desired-chrome` and
`stack-operations` go through it. The functions that ask "tiled or floating?" were left
alone, except `frame-bar`'s shared-tab case, which no longer asks for the layer.
A plan that floats no container is one picture, the plan itself, so it goes the old way.

- A test holds a floating container's chrome equal to that of the same container tiled in
  the same rectangle, its shadow apart, over five trees and two styles. Others cover the
  one shadow, the stacking of two containers and a plain float, a folded float, a zoomed
  window of a float, and focus and group across floats.
- `stack-operations` gets its chrome as a flat list, so `pictures-chrome` parts it again by
  reading the keys. A refactoring for promotion: hand the chrome over already parted.
- The one shadow is carried by the first shown window of the float, since a shadow item is
  anchored to a window. None is drawn for a folded float or while a window is zoomed.
- The gap switch is `*floating-container-gap*` (`src/model/plan.lisp`, exported): NIL is the
  style's gap, 0 is none. Only its NIL case is tested. It goes once the user has chosen.
- The selection outline now goes to whichever tier has the focus, read in the tree that
  holds it.
- Pressing a bar inside a float, or a whole float's folded bar, now finds its container
  (`press-region-holds-p`). No test covers it.
- From reading, not run: a whole float's folded bar can be clicked but not dragged.
  `grab-site` compares the subject with the window under the pointer, and a container never
  matches. A folded plain float can be dragged by its bar.

### The captures

Taken from a headless river in the default style with plain foot windows, and judged by the
agent from the images. They needed no change to the code.

- Seams, rings, titles and the shared tab bar look as they do in the tiles. Of two
  overlapping floats the one with the focus lies whole on top, chrome included, both ways
  round. The selection outline goes round the whole box, and a folded float is one bar
  labelled with its window used last and a count ("b +1").
- The shadow is one shape round the box. With the gap there is one flaw: between the rings
  at the foot of the gap, 2 by 3 pixels of the shadow's hidden part show, twice as dark
  as the rest. It can be seen in the pixels, hardly by eye at the default opacity.
- Gap: the default 8 leaves 2 pixels of background between the two rings. With 0 the box is
  4 pixels larger on each side, since the gap's outer half goes too, and the focused
  window's ring covers its neighbour's edge.
- Not captured: nested containers, accordions, a zoomed window of a float, the user's
  own style.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-18 · step 4 of plan.md done, the user's look (step 5) next · 90dfc5b1

### Produced
- Steps 1 to 3: containers in the floating list, tree commands inside them, toggling
  (commits fc6d602d, aa9431a9, a44abc32)
- Step 4: the drawing (commit 90dfc5b1), checked in captures from a headless river
- nothing minted: what is left is inside this run's plan, under IMP-093

### Learned
- nothing beyond the notes above

### Open
- no records; the inner gap is the user's choice at step 5 (`design.md` § 5)
