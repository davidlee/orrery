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

## Wanted (the user, 2026-12-20)

- With the focus on a float, what arrives floats too, or joins the floating container. A new
  window and a paste do the same. Always: no setting.
- **Size and position**, the user's first instinct, open to ideas: the focused window's size;
  the first space where it fits with the default gap; with none, offset from the focused float
  by the height of a title bar in x and y.

## Proposed (agent, not agreed)

- **"First" is nearest to the focused float**, so that the new one does not land in a far
  corner: try right, below, left, then above, aligned with the focused float's edge.
- **Space is space clear of other floats.** Tiles do not count, or there would rarely be any.
- **The offset skips a corner already taken.** Otherwise two windows opened from the same float
  cover each other exactly. At the edge of the area it turns back, since `clamped-tile` would
  hold the float where the last one is.
- **A pasted window keeps the box size it last floated at**, if it has one
  (`window-remembered-box`), and takes the focused one's otherwise.

To mind: `floating-style` takes the gaps out of a float's style, so the gap must come from the
context's own style; and the offset needs a value when title bars are off.

`RFC-003`'s rule R2 (`rfc-003-command-targets.md`) says where a new window goes in an inner
tree; a lone float has none, so this adds to it. `IMP-091` has the placement of dialogs and
parented windows, which float whatever has the focus.
