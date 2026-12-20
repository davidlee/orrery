inq-8 for SL-037: what a drag press does while the strip is moving, and which drags suppress motion. Narrows DEC-334 from any drag to a tile drag.

- A swap or resize press on a tile while its strip is moving focuses the tile under the pointer, as drawn (DEC-332), and starts no drag. The focus may retarget the motion.
- A float can be moved or resized at any time. The strip keeps easing beneath it.
- A running tile drag (:swap or :resize) suppresses motion: camera changes during it are drawn at rest, and nothing resumes when it ends.
- A press on a partly visible tile of a strip at rest behaves as before this slice: it focuses, the strip scrolls at once, and the drag starts. Its accidental swap is ISS-046.

Evidence (model code, 2026-12-16): half-width columns a b e, focus moved from a to e. A swap press at x 700 on the first frame grabs b; after the snap the pointer is over e, and a release without moving swaps b and e.



Amended 2026-12-16 (user, on F-1 of RV-213, "yeah"): a scroll caused by releasing a tile drag is drawn at rest too, for a swap and for a resize. It covers the exchange a swap drop makes and a last resize step that arrives with the release. Evidence: a swap drop of b onto a partly visible c first drew the strip with b back where it was picked up, so the other columns jumped 400 px left and slid 184 px back.

Note 2026-12-16 (agent, on the reopened F-1 of RV-213; applies the rulings above, no new ruling): a tile drag can start and end inside one manage sequence, so that no render sees it running. Its scroll is drawn at rest too. Render therefore asks whether a tile drag has run at any time since the last render.


## Amended (SL-040 reconcile, 2026-12-20; RV-266)

A carry that can place among tiles also rests the strips, from the next render (DEC-389).
