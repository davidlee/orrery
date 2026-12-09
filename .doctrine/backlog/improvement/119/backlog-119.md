# IMP-119: Shadows for gapped tiles: a window with a gap casts a shadow as a float does, with style-settable offset, opacity and colour

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Problem

Only a float casts a shadow (SL-016 § The shadow, DEC-184). A tiled window with
a gap around it — the common case, and the one where a gap exists to be drawn
into — casts none, so a gap reads as dead space rather than as depth.

The shadow's shape is also not where it should end: `style-float-shadow` is
`(offsets colour)`, one positive integer per layer applied to both axes, with
the opacity baked into the colour's alpha byte. A shadow wants an x offset and
a y offset of its own, an opacity, and a colour.

## Sketch

- A tile casts the shadow a float casts, clipped to its own tile, so it fills
  the room the gap gives it and can never fall on a neighbour. No gap, no
  shadow.
- One style value, `:shadow ((x y) opacity colour)`, nil for none, replacing
  `:float-shadow`.
- The shadow stays out of hit state on both sides: orrery's `hit-rect` does not
  grow by it, and river passes the pointer through its empty input region.

Served by the prototype run SL-023 (`.doctrine/slice/023/`), which answers
whether it reads on screen and whether the style shape is right. Outcome is
recorded here at harvest.
