inq-4 for SL-037: what hit-testing and pointer reads follow during a camera scroll.

- All pointer-facing reads use the frame plan: `hit-tile`, the drag-start site, swap destination and above-tier lookups, and chrome press regions. What is drawn is what is hit.
- River already routes client pointer input against the drawn scene surfaces, and chrome surfaces are rendered from the frame plan, so frame-plan hit-testing keeps drags, chrome presses and client clicks consistent.
- The stored target plan remains authoritative for layout state, `plan-current-p`, drag tree comparisons and plan mutation. Motion does not enter those. The `camera` query and control reads stay on the target camera unless a later reason appears.

Rejected:
- Target plan for pointer reads (IMP-103 OQ-2 proposal): stable across animation timing, but disagrees with river's client-surface hit test and drawn chrome; drag edges and grids would use target geometry while the visible window is offset; needs a separate target-tier read beside the frame tiers.
- Split by interaction: two pointer rules without a concrete mismatch to justify them.

Consequences:
- `drag-start-site`, swap dragging and chrome presses read the frame tiers' plans.
- Frame plans used for hit-testing are pruned against live windows the same way render's are, so a closed window cannot be hit.
- Freshness and drag-liveness checks continue reading stored target plans and target camera.


Amended 2026-12-16 (user, on inq-8 of SL-037, "A"): a tile drag cannot start while its strip is moving, so the drag-start site reads the frame plan to choose what to focus. See DEC-339.
