# ISS-052: A tiled bar leaves out its border where a float's bar happens to line up with it

Found while checking the repairs of SL-036's first checkpoint (RV-240). Older than that slice.

`followed-p`, in `bar-items` (`src/model/chrome.lisp`), asks only that the bar drawn is a tile's. The bar that follows may be a float's:
one whose box starts exactly where the tile's bar ends, over the same span. The tile's bar then leaves out its border there, though the two
share no edge. The other way round is right, and `shaded-floats-that-line-up-keep-their-whole-borders` holds it.

Give `following-bar-p` the tiled bars only.

## Resolved, 2026-12-29

Reproduced, then fixed as proposed: `bar-items` compares the tiled bars only with each
other. It showed only when every float was a plain window: with a floating container,
`plan-pictures` draws the tiles and each float apart. Test:
`a-tiled-bar-keeps-its-whole-border-where-a-floats-bar-lines-up`.
