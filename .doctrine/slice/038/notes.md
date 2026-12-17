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

## Saved across a restart (`16790a8b`)

- A floating entry is saved as `(weight marks box item)`, the item an identifier or a
  container, as a tree child's is. Tree children and floats now share the encoder
  (`encode-children`), the checks (`item-problem`) and the rebuild (`children-from-saved`).
  The stopgap of `66f99d05`, which saved the windows as separate floats, is gone.
- A float that lost windows over the restart is settled by `edit-floating`, so one window
  left is a plain float in the box (R7).
- The format is 9, and **a file of format 8 is still read** (`restart-format-readable-p`):
  each body of 8 is one of 9 that floats no container. So the live file needs no conversion
  and no cutover script as in CHR-046. DEC-194 allows a migration when a change warrants it;
  this one is empty. The agent chose this and the user has not ruled on it. SPEC-004 still says "No
  migration exists" and format 8.
- Going back to code of format 8 starts fresh, as with every format before.
- A group that the stopgap already split in a format 8 file stays split.
- From reading, not run: a float whose saved rule no longer resolves takes the default rule,
  the first of `*rules*`, even a root-only one. A nested container in the tiles does the same.
- `t/restart-headless.lisp` restarts orrery on a headless river with a container of two floating.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-18 · plan.md step 6 and persistence done; the rest of step 7 open · 16790a8b

### Produced
- Steps 1 to 4: containers in the floating list, tree commands, toggling, drawing
  (commits fc6d602d, aa9431a9, a44abc32, 90dfc5b1); floats without gaps (aadbe2c9)
- Step 6: a new window enters the floating container with the focus (6ee9e027)
- Persistence: format 9, reading 8 (16790a8b)
- nothing minted: what is left is inside this run's plan, under IMP-093

### Learned
- nothing beyond the notes above

### Open
- no records; owed under `plan.md` step 7: `just perturb` (POL-002), the revisions of
  ADR-004, ADR-005 and SPEC-004, and the user's choice to keep it in place or re-slice
