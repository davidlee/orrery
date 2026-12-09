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

## Prototype in config (SL-023 step 1)

`~/.config/orrery/init.lisp` has `float-shadow`: `(float-shadow :offsets '(4 10
20) :colour "#1a1a2e" :opacity 0.2)` sets `:float-shadow` through `set-style`,
which shows at once. Opacity is a real; offsets are the shipped per-layer
reach, right and down alike.

Gaps it marks:

- The shipped look is close to invisible: two layers at 3 and 6, each
  `#00000014` (about 8% alpha). It went unnoticed until looked for, so
  whatever lands has to read at a glance.
- x and y offsets cannot differ (D3); all layers share one colour (D2).

Served by the prototype run SL-023 (`.doctrine/slice/023/`), which answers
whether it reads on screen and whether the style shape is right. Outcome is
recorded here at harvest.

## Outcome (SL-023, landed 2026-12-09; promote in place)

**Delivered.** A visible tile with a gap casts a shadow, clipped to its own
tile so the gap and not the style sets its depth, and cut by every placed tab
bar so no shadow reaches a neighbour or a bar (DEC-227, DEC-229). A float's is
whole. A layer is the border box thrown, then grown, less the box (DEC-228).
Hit state is untouched on both sides: `hit-rect` does not grow by it and river
passes the pointer through its empty input region. The look was approved by
eye; the float's shape changed with D7–D9 and that change was the point.

**Not delivered — the style value.** `:shadow ((x y) opacity colour)` and the
retirement of the reaches below are what is left, and they are one piece of
work (QUE-012 decides how one value says a throw and a thickness):

- `orrery.model::*shadow-offset*` — a special holding what belongs in the
  style (DEC-223 reach).
- the config handle `float-shadow`'s `:offset`, which sets that special.
- `shadow-strip-rects`'s `:offset`, which no production call passes.

So this item stays `started` until the style carries the throw.

**Found on the way.** ISS-030 — the camera property fails on a zero-width
recent tile (property seed 4), never reads the shadow.
