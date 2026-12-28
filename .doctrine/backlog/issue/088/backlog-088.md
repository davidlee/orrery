# ISS-088: Directional focus from a wide window's outer edge goes to a narrower one that reaches no further

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

With the grid (IMP-256), left from the first cell of a stretched last row goes to the row
above, and right from the last one likewise, though the cell reached has the same outer edge.
Left from that narrow cell goes nowhere. The fallback of DEC-018 compares centres only.

## Tried and backed out (2026-12-28)

The user agreed to a fix on condition that nothing relied on the quirk. The fix: the fallback
takes only a window whose far edge is strictly past the focused one's. Something does rely
on it.

- `group-up-groups-the-window-with-the-window-above` and `group-down-...-below`
  (`t/commands.lisp`) failed. In `(share-h () a (share-v () b c) d)`, up and down from `a`
  choose which of `b` and `c` to take. That is the same geometry as the grid's case with the
  axes exchanged, so no rule on edges can part the two.
- `directional-focus-goes-beyond` (`t/properties.lisp`) failed, since it states the
  centre-only fallback. That alone would only have been a test to update.
- Old and new were compared over 3000 generated trees for each of three styles, and 3000 sets
  of floats. About 22% of the steps between tiles became no step at all. From 0.3% to 0.8% of
  starting windows, and 5.8% of floats, could no longer reach some window by any sequence of
  directions.

So up and down from a tall window beside a stack, master-stack's master included, are what
the fallback is for, and left and right from a stretched cell are its price.
