# ISS-053: A title is drawn on a tile with no extent where boxes share a border

Found while checking the repairs of SL-036's first checkpoint (RV-240, F-6). Older than that slice.

Where boxes share an inner border and there is no gap, the leaf insets are negative, and `inset-tile` makes a box of a few pixels from a
tile with no extent. `request-reserve` (`src/model/plan.lisp`) no longer draws a folded strip from such a tile. Its `:title` clause still
draws a title, for a window whose rounded tile has a height of 0: with titles on, two windows in an area one pixel high.

The guard could stand before both clauses. Not reproduced: worked out from the code.
