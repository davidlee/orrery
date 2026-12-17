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
- The gap switch of the first version is gone: see "Floats have no gaps" below.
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
- The shadow is one shape round the box.
- Not captured: nested containers, accordions, a zoomed window of a float, the user's
  own style.

## Floats have no gaps (user, 2026-12-18)

"Floats should always render without gaps, irrespective of tile layer style." This covers
every float, plain ones too, and a nested gap.

- `floating-style` (`src/model/style.lisp`) is the one statement of it. `show-floating`,
  `item-style`, `float-picture`, `lifted-item-box` and `write-float-box` go through it.
- A tile that floats keeps its size and leaves its gap behind. A float whose box was made
  before this shows half the old gap larger on each side.
- With no gap the focused window's ring covers its neighbour's edge in the float, as it
  does between tiles without a gap.
- A maximised window of a float still takes the tiles' gap, as a maximised tile does. The
  ruling was not taken to reach it: it is no longer drawn as a float.
- `worked-float-style` in the tests gets its inset of 7 from a ring, since a float has no
  gap to inset it.

## Step 6: new windows follow the focus (R2)

- `place-in-context` takes `:follow`, which only adoption passes: with the focus in a
  floating container the window enters that container, by the same policy and hint. Attaching
  and `toggle-floating` still enter the tiles. A window claim still wins over both.
- "The focus" is the seat's in the current context's cell, as it always was for tiles. With
  the keyboard in a pad or on a pin, a new window therefore joins the float last focused in
  the context beneath. R2 does not speak of this case.
- Not done, since it cannot arise yet: R2 has a window opened in a pad's floating container
  join that pad. No floating container can be in a pad, and adoption places only in the
  current context. Owed with the first way to put one there.

## A restart, before persistence is done

The user means to promote before step 7. Run on a headless river at `90dfc5b1`: after a
restart the windows of a floating container were **in no context**, since
`encode-floating` left the whole entry out. As a stopgap it now saves each window as a float
of its own in the container's box. The group, its rule and the marks inside it are lost.
The file format stays at 8. Persistence proper (format 9) is still owed and replaces this.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-18 · steps 4 and 5 of plan.md: drawn, floats gapless; the user means to promote · aadbe2c9

### Produced
- Steps 1 to 3: containers in the floating list, tree commands inside them, toggling
  (commits fc6d602d, aa9431a9, a44abc32)
- Step 4: the drawing (commit 90dfc5b1), checked in captures from a headless river
- Floats without gaps (commit aadbe2c9); a restart keeps a floating container's windows (66f99d05)
- nothing minted: what is left is inside this run's plan, under IMP-093

### Learned
- nothing beyond the notes above

### Open
- no records; persistence of floating containers, and the revisions of ADR-004 and ADR-005,
  are owed (`plan.md` step 7)
