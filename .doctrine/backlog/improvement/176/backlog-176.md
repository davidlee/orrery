# IMP-176: A bar of odd thickness at a half-pixel offset is drawn one pixel off

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found in SL-036 PHASE-02 (RV-233 F-2). `round-rect` rounds each edge of a tile, halves to even. A minimised child's tile is
`:bar-height` plus its room thick. When that sum is odd and the tile starts on a half pixel, the two edges round different ways,
and the bar is drawn one pixel thinner or thicker than `:bar-height`.

Example: `(share-h () b (:minimised a) c)` in 120 pixels, bar height 21, room 16: the bar's tile runs from 51.5 to 88.5, is
rounded to 52 and 88, and the bar is 20 thick.

Rounding halves up would keep every whole extent whole. It would also move tiles that the tests state today (an accordion at
y 50.5, for one), so SL-036 left it.

**2026-12-29:** to be done with IMP-100, by one change to `round-rect`. The sketch is there. Done the same day; the example above is now a test.
