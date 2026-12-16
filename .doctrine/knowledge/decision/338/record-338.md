inq-7 for SL-037: which step reads the motion clock and advances the strip.

- Render, and only render, notices that a shown cell's target changed, starts or retargets its motion, reads the clock once for the pass, and records the offset it drew.
- Retargeting and pointer reads use that recorded offset, so they match the screen.
- Arrange keeps working on the time-free target plan and knows nothing of motion.
- The check that suppresses motion during a drag (DEC-334) moves from the arrange boundary to render. It stays one predicate.
- The first render of a motion draws the strip where it already was, so movement is seen about one frame later.

Evidence: after a manage that resizes a client, river starts render when the clients answer or after 100 ms (river/WindowManager.zig:385-388). At 100 ms of a 180 ms cubic-out motion about 91% of the travel is done (calculated), so a motion started in arrange could lose most of its frames when a window opens. Precedent: WM-RENDERED-LAYERS, written only by RENDER.
