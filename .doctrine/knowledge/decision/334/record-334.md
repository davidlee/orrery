inq-5 for SL-037: which camera changes animate.

- Any target camera change animates through the general frame-plan stage: focus-driven scroll, root `:width`/`:margin` changes, style changes, tree edits and output/area changes. The motion layer needs no provenance check; it sees the target camera differ from the frame camera and retargets.
- Exception: while a drag is active, camera motion is suppressed. On drag start any live motion cancels by snapping the frame camera to the target camera; each camera change during the drag snaps the frame camera to the new target. Ending the drag does not resume a deferred tween, because the frame camera already equals the target; later camera changes animate normally.
- The suppression is **one predicate** at the arrange/motion boundary (`drag-running-p`), not code in the drag module: drag never calls motion code.
- Drag hit-testing and outlines read geometry through the frame-plan helper required by DEC-332 even though frame and target cameras are equal while suppression is active. No target-plan shortcut.
- Future switch to A (animate during drags): remove or flip that predicate, then add tests that the camera animates during resize and swap and that destination/outlines follow the frame plan. Cost is small to moderate, bounded to that seam. The residual risk is behavioural: a resize drag streams column width at pointer rate, so a tweened camera can lag or overshoot the visible dragged edge. A narrower rule (for example suppress during resize only) fits in the same predicate.

Rejected:
- A, animate during active drags now: camera tween can fight the pointer-streamed resize edge.
- C, only focus-driven camera changes animate: requires classifying why the camera moved; mixed causes such as closing the focused window change focus and tree together; more branches and likely converges on B once drag is handled.

Consequences:
- Drag start cancels any live camera motion.
- Tests cover suppression during a drag and normal animation after it ends.
- Drag hit-testing and outlines use the frame-plan reader, keeping a later switch to A local.


Amended 2026-12-16 (user, on inq-6 of SL-037, "A"): a motion starts from the offset that keeps the held window where it was last drawn, not from target camera minus frame camera. See DEC-337.


Amended 2026-12-16 (user, on inq-7 of SL-037, "A"): the suppression predicate sits in render, which alone starts and advances motion, not at the arrange boundary. See DEC-338.


Amended 2026-12-16 (user, on inq-8 of SL-037, "A"): only a running tile drag (swap or resize) suppresses motion, and a tile drag cannot start while its strip is moving. Float drags do not affect motion. See DEC-339.


Amended 2026-12-16 (user, on inq-9 of SL-037, "A"): a camera change eases only between two unzoomed run-h layouts whose tiles the last render drew; otherwise the strip is drawn at rest. See DEC-340.
