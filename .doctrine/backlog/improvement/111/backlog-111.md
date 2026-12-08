# IMP-111: Resize a float from a drag, and give floats the movement and magnitude keys

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

IMP-109 gave a float a pointer move; this is the rest of REQ-016's criterion 2
and the keys CON-001 owes it. Split out of IMP-091, which keeps the dialogs,
the parent rule and the initial placement. No slice: one pure function, one
drag kind, one command choke point.

## Sketch

### The box edit (pure, `src/model/plan.lisp`)

`moved-box` moves a box. This adds its sibling

    (resized-box box area style edges dx dy)

— the floating tile, the edges of EDGES moved by the total delta, every other
edge held still, the result clamped so the tile keeps `style-float-margin`
inside the area and no side falls below the floor, read back as fractions of
the padded area. EDGES are `:left :right :top :bottom`, the vocabulary a tile
resize already uses, and the same grid picks them at the grab (`grid-edges`,
`nearest-edge`): a corner moves two, a side one.

Clamping is the move's discipline with one difference worth stating: a clamped
move leaves the float where it was shown, a clamped resize stops the dragged
edge (the opposite edge is the one that stays).

### The pointer (a new drag kind, `:grow`)

`site-drag` answers `:grow` where it answers `:move` today: a `:resize` request
over a float gives `:grow` with edges from the grid, and a `:swap` request over
one still gives `:move`. Start changes not at all — the press takes the focus,
the drag holds a fresh plan, the edges are fixed at the grab.

`drag-live-p` gives `:grow` the move's premise (the float's continuing
membership of the floating list), not the resize's plan equality: it writes a
box, not the tree.

The step is `move-float`'s twin, `resize-float`, writing `(floating-box cell
window)` from the box the grab found, read back in the rendered area and style
exactly as a move is, so a step the clamp held back leaves no blind zone.

### The keys

`edit-focused-window` is the choke point where every tree-shaped command
refuses a float today:

- `grow-*` / `shrink-*` move the one edge its side names, by `*resize-step*` of
  the float's own tile extent on that axis — the same proportional step a tile
  resize takes, so one press is about 5% and the two halves of the mechanism
  agree;
- `move-*` moves the box by the same step. On a float "move left" can only mean
  move the box left: there is no neighbour to place against.

Both go through `resized-box` and `moved-box`. No second geometry path.

### Verification

- `resized-box`: opposite edge pinned, clamp at the margin, floor honoured, a
  corner moves both axes, a delta of zero returns the box.
- `site-drag`: `:resize` over a float gives `:grow` with the grid's edges;
  `:swap` still gives `:move`; a tiled `:resize` is unchanged.
- A `:grow` step writes the box and leaves the tree alone; the drag survives a
  box write and dies when the window leaves the floating list.
- Headless gesture against real river: press-resize on a float, moves, release;
  the tile's width grows by the pointer's travel. (IMP-109's `:move` has no
  such case yet; write the fixture so both can share it.)

## Choices to settle

CH-1 **Floor.** A float resized to nothing is RSK-001: a zero-area window can
hold focus unseen. Either a new `style-float-min` (a minimum side in pixels,
checked like `float-margin`, so it is configurable) or a module constant. The
style value is the honest home; the constant is smaller.
CH-2 **Key step.** `*resize-step*` of the float's own extent (proposed) or a
fixed pixel step. Own-extent reuses the knob that exists and keeps a small
float's presses small.
CH-3 **Movement keys on a float.** Proposed: the box moves, because CON-001
binds the pointer's move to a key. The alternative is to leave `move-*`
refusing, which satisfies CON-001 for resize only.
