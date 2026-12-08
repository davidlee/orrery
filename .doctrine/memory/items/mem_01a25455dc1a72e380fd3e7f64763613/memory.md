A client is free to ignore a proposed size: a terminal will not shrink below
its own minimum. It then draws the size it kept, at the placement's origin, and
river does not clip it. So `placement-rect` is *proposed* space, not drawn space.

Anything orrery draws round a window, and anything it hit-tests, reads
`orrery.model::window-drawn-rect` (`placement-rect` where the client reports no
larger size, else the reported size at the placement's origin), never the
placement. The symptom when this is missed, reported by the user on a float at
its floor: the ring cuts through the window it was meant to frame, and the
window's own border is unpressable.

The same asymmetry bites a resize: a drag that shrinks a box below the client's
minimum writes a box the client cannot follow, so pointer travel on the way back
out moves nothing (a blind zone as big as the minimum). `float-min-tile` takes
the reported size for that reason; `+float-min-side+` is only the floor for a
client that reports nothing.

Cost of checking: a size query per window per render — orrery already makes one
for the client origin of every ring strip.