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

## Wanted

- With the focus on a lone float, a new window opens as a new float, not as a tile.
- A paste with the focus in a floating container: probably joins it, as a new window does.
  Not ruled.

## Questions

- Does a paste with the focus on a lone float also make a float?
- What box does the new float get: the size of the focused one, offset from it, or the usual
  box of a window that is floated?
- Always, or by a setting?

`RFC-003`'s rule R2 (`rfc-003-command-targets.md`) says where a new window goes in an inner
tree; a lone float has none, so this adds to it. `IMP-091` has the placement of dialogs and
parented windows, which float whatever has the focus.
