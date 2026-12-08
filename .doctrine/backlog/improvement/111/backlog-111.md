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

## Choices, as sketched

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

## Choices settled

CH-1 **Floor.** A module constant: `+float-min-side+`, 10 px, in
`src/model/plan.lisp` ("don't care heaps", the user). A style value is the only
place a user could change it, and nothing asked to; promoting it to
`style-float-min` is the move if that changes. It is the least extent of the
*window*; `float-min-tile` gives the tile's floor by adding the leaf insets (see
below).
CH-2 **Key step.** `*resize-step*` of the float's own extent, as proposed.
CH-3 **Movement keys on a float.** The box moves, as proposed: CON-001 binds
the pointer's move to a key, and a card that titles itself "the movement and
magnitude keys" cannot leave half of them inert.

## Landed

Change `lyzrzwms`, 2026-12-08. 9531 unit checks and 1070 integration checks
green, `lint: 0 warnings`.

What the sketch got right: one pure resize, one drag kind, one command choke
point, the clamp and the floor.

What it got wrong, and what replaced it:

- **One step writer, not two twins.** `move-float` and the sketched
  `resize-float` would have been the same three lines twice; they are
  `write-float-box` in `src/wm/wm.lisp`, a writer of a float's box from the
  area and style the step is displayed with. `drag-step-live` picks the box
  function, `moved-box` or `resized-box`, by kind.
- **`move-*` needed the same geometry**, so "SHARE of its own extent, that way"
  is read once, in `side-extent` and `side-offset`, and the key twins are
  `stretched-box` (one side out) and `nudged-box` (the whole box across), each
  a thin call on the pointer's function.
- **The clamp needed its own room.** A tile resize clamps to the plan's
  containers; a float's own sides clamp to `float-room`, the area inset by the
  style's float margin and capped so an area too small for that margin still
  leaves `+float-min-side+` on each side.

Files: `src/model/plan.lisp` (`float-room`, `float-min-tile`, `resized-tile`,
`resized-box`,
`stretched-box`, `nudged-box`, `side-extent`, `side-offset`,
`+float-min-side+`), `src/model/drag.lisp` (the `:grow` kind, its premise),
the `src/wm/drag.lisp` step, `src/wm/wm.lisp` (`write-float-box`),
`src/commands/commands.lisp` (`edit-float-box`, `stretch-float`, `nudge-float`,
`move-edge`, `move`), and SL-016's design (§ Sizing and moving a float, § The
pointer).

Tests: `t/plan.lisp` (a dragged edge, a corner, the margin, the floor as a
window's, the least tile, the room's cap, a motion of nothing, a key's share, a
nudge), `t/drag-session.lisp` (the `:grow`
site, its steps, the release, the unfloat, the margin), `t/commands.lisp` (the
eight size and move keys, the tree untouched), `t/drag-headless.lisp` (a real
river grows a float by the pointer's travel, and moves one — IMP-109's missing
case, on the fixture the two now share).

### The floor, corrected

Change `rpxqwlvu` (2026-12-08), after the user tried the build: a float Sized
down past the margin lost its window before it lost its tile. The tile stopped
at 10 px, but the leaf insets spend 7 px a side, so the placement inside it was
0 wide and the leaf step hid it: the focus sat on a float showing nothing, which
is what RSK-001's floor was meant to prevent. The floor was on the wrong box.

`float-min-tile` now answers it — `+float-min-side+` of the *window* the tile
places, plus the insets the tile spends around it — and `resized-tile` and
`float-room`'s cap both work in that: 24 px of tile and 10 px of window under the
default style. The floor is still a resize's; a box stored smaller is displayed
as stored, and SL-016's design (§ Sizing and moving a float) says so.

### The floor, as reported and as verified (2026-12-08)

After `rpxqwlvu`, the user reports a squeezed float is "still the same", with a
crop showing a window about 94 by 81 px inside a 3 px ring — a tile about 108 by
95, well above the floor, not a window at its least. No repro so far.

What is verified here:

- the model, by both paths. Thirty `shrink-right` then thirty `shrink-down` on a
  float under a 7 px-inset style leaves a placement of 10 by 10, visible;
  `a-dragged-edge-shrinks-the-float-no-further-than-the-floor` walks the
  pointer's own path (`resized-box` → `floating-tile` → `leaf-placement`) to the
  same 10 px window.
- that a floor is a resize's: a box stored smaller shows as stored.

So either the running build predates the change, or the repro is other than a
drag to the floor. Open until the repro is in hand.

A neighbouring defect, found in the same test: a press on the float's *border* —
the part most visible once it is small — hit nothing at all, since `hit-tile`
read the placement and not the drawn rect (IMP-112, resolved). A border press now
starts the drag, so a small float is grabbable by its ring.

### The floor, resolved: the client's own minimum (2026-12-08)

Change `60da0a7f`. The user found the repro by restarting onto the build: the
squeezed float "stops at a square about 5-10 px wide", so it *is* the floor, and
the observation that settles it is theirs — the tile stops at 10 px while the
terminal will not shrink below its own minimum, so ghostty keeps drawing a window
wider than the placement the ring is drawn round. The border cut through the
window because chrome went round the space *proposed*, not the space the window
actually draws in.

Two rules, one cause:

- **Chrome follows the window drawn.** `window-drawn-rect` is the placement, or
the size the client reports when that is larger: a client is not clipped to its
placement. `ring-strips`, `shadow-strips`, `swap-tile-outline` and `hit-tile`
all read it, so the border sits outside the window wherever the window went, and
with `hit-tile` (IMP-112) the press follows the border it can see.
- **The floor was *not* the client's** — see below. The first cut of this change
also made `float-min-tile` take the size the window reports. That stopped the
squeeze, but at the wrong number.

`float-room`'s margin cap works in the policy floor: the room is about where a
float may sit, and a client larger than the room cannot be helped by a clamp.

Tests: `a-larger-client-is-ringed-where-it-draws`,
`a-client-bigger-in-one-axis-alone-extends-only-that-axis`,
`a-press-where-a-window-outgrows-its-placement-hits-it`; the hit-tile rule that
a client-less plan reads the placement alone is unchanged and still stated
(`a-tile-is-the-placement-rect-whatever-the-client`).

### A reported size is not a minimum (2026-12-08, the same day)

The user took `60da0a7f` to a real client within the hour: an imv pane showing a
small image, popped to floating while nearly fullscreen, refused to scale below
*nearly fullscreen*. So the squeeze stopped — but at the size the client happened
to be drawn at, which is not the least it will take. `window-size` is what the
`dimensions` event last reported, i.e. a sample of where the client is; using it
as a floor makes the drag sticky at the entry size, which is exactly the blind
zone the previous paragraph meant to remove, only somewhere else.

The client's real minimum comes from one channel only —
`river_window_v1.dimensions_hint` (`min_width`/`min_height`, content pixels, 0
meaning "no preference"), fed in river by `xdg_toplevel.set_min_size` and, for
Xwayland, `WM_NORMAL_HINTS` `PMinSize`. Orrery ignores that event today: the
generated binding has a default no-op method. Plumbing it is IMP-091's.

So `c9b77e1e` puts the floor back on the policy and raises the placeholder to
`+float-min-side+` = 100 px a side — deliberately generous, so a float stops
well before showing nothing of itself (RSK-001) — and `float-min-tile`,
`resized-tile`, `resized-box` and `stretched-box` take no client size at all,
so nothing can reintroduce the sample as a floor by accident:
`a-grow-step-stops-at-the-floor-whatever-size-the-client-reports` drives a grow
drag on a window reporting 1900 by 1000 and gets the 100 px floor.

What survives from `60da0a7f`, unchanged and still right: `window-drawn-rect`.
The ring, the shadow, the swap outline and the hit test follow the size the
client draws, whether or not that size is its choice.

Tests: `a-dragged-edge-shrinks-the-float-no-further-than-the-floor` and
`a-least-float-tile-is-the-windows-floor-plus-the-insets-around-it` re-stated
against 100, `the-float-room-caps-the-margin-to-leave-a-least-tile` against a
114 px least tile. 9560 unit checks, 1070 integration checks, `lint: 0 warnings`.

## After this

IMP-091 keeps: resize (now done here), the parent rule, dialogs floating by
default, `dimensions_hint` placement, `window-center`, whether the clamped box
is stored, and whether a float is told it is not tiled.
