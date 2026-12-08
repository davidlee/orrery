`clamp-offset` (src/model/geometry.lisp) is not a "keep the rect inside"
clamp. It clamps a rect's origin to
`[area-origin − size + margin, area-far-edge − margin]`, so the rect may hang
over either edge and the guarantee is only that `margin` pixels of it remain
over the area. `floating-tile`/`clamped-tile` apply it with
`style-float-margin` (default 32), which is why a float may sit half off the
screen and why a drag right to the area's edge leaves the tile's *origin* at
`area-width − 32`, not at `area-width − width`.

Consequence for anything that writes a float box from a pointer motion:
compute the moved tile, clamp it, and take the box back from the **clamped**
tile (`moved-box`, IMP-109). Storing the unclamped fraction would put the box
far outside 0..1 — harmless on screen (the clamp is recomputed per plan) but it
drifts once the output is resized, and it can exceed the sendable rect range
(`sendable-rect-p`, `unsendable-float`).

A drag must also recompute from the grab box and the *total* delta, never from
the last box: the read-back makes each step's box the shown position, so an
incremental update would compound the clamp and leave a blind zone at the edge.
