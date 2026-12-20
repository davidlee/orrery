# IMP-204: What arrives follows a focused float: new windows and pastes do not fall to the tiles

Raised by the user, 2026-12-20, out of the embeds trial (`SL-043`): rough edges around
floating windows, of which these are two. More may join them.

## Now (read in the code, not tried)

| Focus in | A new window | A paste |
|---|---|---|
| a window that floats alone | the tiles; into the float, as a group, only after `split-*` | the tiles |
| a floating container | that container, beside the focus | the tiles |

`entry-site` (`src/model/tree.lisp`) decides it. A new window passes it the focus to follow
(`place-in-context` with `:follow`); a paste follows only into an embed's home (`SL-043`).

## Ruled (the user, 2026-12-20)

- With the focus on a float, what arrives floats too, or joins the floating container. A new
  window and a paste do the same. Always: no setting.
- **Size and position:** the focused window's size;
  the first space where it fits with the default gap; with none, offset from the focused float
  by the height of a title bar in x and y.
- **"First" is nearest to the focused float**, so that the new one does not land in a far
  corner: try right, below, left, then above, aligned with the focused float's edge.
- **Space is space clear of other floats.** Tiles do not count, or there would rarely be any.
- **The offset skips a corner already taken.** Otherwise two windows opened from the same float
  cover each other exactly. At the edge of the area it turns back, since `clamped-tile` would
  hold the float where the last one is.
- **A pasted window keeps the box size it last floated at**, if it has one
  (`window-remembered-box`), and takes the focused one's otherwise.

After `split-*` on a lone float, the next window still joins it as a group (R2, as amended
2026-12-18). Nothing ruled here changes that.

To mind: `floating-style` takes the gaps out of a float's style, so the gap must come from the
context's own style; and the offset needs a value when title bars are off.

`RFC-003`'s rule R2 (`rfc-003-command-targets.md`) says where a new window goes in an inner
tree; a lone float has none, so this adds to it. `IMP-091` has the placement of dialogs and
parented windows, which float whatever has the focus.

## Terrain (read in the code, nothing tried)

- Both go through `place-in-context` (`src/wm/context.lisp`), which only inserts in a tree:
  adoption by `src/wm/wm.lisp`, `paste-windows` by `attach-to-context`. `paste-windows` gives
  `:follow (focused-embed)`, so it follows only into an embed; adoption always follows.
- `entry-site` (`src/model/tree.lisp`) is where a lone float falls to the tiles.
- The place of the new float can be one pure function beside `floating-tile`, `box-of-tile` and
  `clamped-tile` (`src/model/plan.lisp`), from the focused box, the other floats' boxes, the
  area and the style to a box. Kept apart from what decides that a window floats, so that
  `IMP-091` can use it for dialogs.
- `add-floating` (`src/wm/cell.lisp`) appends a child that has a box.
- `attach-to-context` refuses a context that draws no tiles (a pad, the pins). A window that
  will float need not be refused there. What a new window does with the focus on a float in a
  pad or among the pins has not been looked at.

## Settled in the sketch (the user, 2026-12-20)

- **Several windows pasted onto a lone float** float one each, each placed from the one before.
  To group them, `split-*` on the float first, then paste.
- **The offset** is the style's `:bar-height`, whether titles are on or off.
- **The keyboard in a pad or on a pin** changes nothing: what arrives goes to the current
  context, by the window last focused there. R2 is amended to say so.

## Built (2026-12-20)

- `entry-site` answers `:float` for a lone float with no hint on it; `place-in-context` then
  floats each window (`open-float`), and `paste-windows` follows the focus as adoption does.
- `opened-float-box` (`src/model/plan.lisp`) is the place, pure, for `IMP-091` to use. It
  measures floats as drawn, title included (`shown-float`, shared with `show-floating`).
- Chosen by the agent: when no free corner lies within the area, as for a float nearly as large
  as it, the steps may overhang as far as the float margin allows. A hint on a tile lapses when
  the new window floats. Pins and pads are not counted as floats to keep clear of.
