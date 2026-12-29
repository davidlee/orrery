# ISS-053: A title is drawn on a tile with no extent where boxes share a border

Found while checking the repairs of SL-036's first checkpoint (RV-240, F-6). Older than that slice.

Where boxes share an inner border and there is no gap, the leaf insets are negative, and `inset-tile` makes a box of a few pixels from a
tile with no extent. `request-reserve` (`src/model/plan.lisp`) no longer draws a folded strip from such a tile. Its `:title` clause still
draws a title, for a window whose rounded tile has a height of 0: with titles on, two windows in an area one pixel high.

The guard could stand before both clauses. Not reproduced: worked out from the code.

## Resolved, 2026-12-29

Reproduced after the rounding change (IMP-100), with an inner border of 3 and no gap: two
windows in an area 1 to 3 px high got two titles, 3 px high, and in one 4 px high the tile
that rounds to nothing still got one. The same held across. A tab row (`tab-reserve`) had
the same fault, also where `:nested-gap` differs from the gap.

`drawn-box` (`src/model/plan.lisp`) is the one guard: the inset box of a tile, or the tile
itself when it has no area. Titles, strips, tab rows and an allotment's box use it. Test:
`a-tile-with-no-extent-gets-no-bar-where-boxes-share-a-border`.
