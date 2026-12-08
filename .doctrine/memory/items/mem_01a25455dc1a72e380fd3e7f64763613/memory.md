A client is free to ignore a proposed size: a terminal will not shrink below
its own minimum. It then draws the size it kept, at the placement's origin, and
river does not clip it. So `placement-rect` is *proposed* space, not drawn space.

Anything orrery draws round a window, and anything it hit-tests, reads
`orrery.model::window-drawn-rect` (`placement-rect` where the client reports no
larger size, else the reported size at the placement's origin), never the
placement. The symptom when this is missed, reported by the user on a float at
its floor: the ring cuts through the window it was meant to frame, and the
window's own border is unpressable.

The same asymmetry does *not* make the reported size a floor. `dimensions` says
where the client is drawn, and a pane popped to floating while nearly fullscreen
reports nearly fullscreen; feeding that to a resize floor made the drag sticky
there and the float could never be made small again — the user hit this on the
first cut, 2026-12-08. A minimum comes from exactly one channel,
`river_window_v1.dimensions_hint` (0 meaning "no preference"), which orrery does
not handle yet (IMP-091); until then the floor is `+float-min-side+`, a
placeholder 100 px a side.

Cost of checking: a size query per window per render — orrery already makes one
for the client origin of every ring strip.