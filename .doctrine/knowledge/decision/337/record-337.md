inq-6 for SL-037: how far from rest the strip starts when its target camera changes. Amends how DEC-329 and DEC-334 calculate the starting offset.

- When the target camera changes, the held window is the most recently focused window that is a tile in both the layout last drawn and the new target plan.
- The motion's starting offset is the held window's drawn x less its x in the new target plan. The offset eases to 0. The frame plan is the target plan with its camera-moved entries shifted by the current offset.
- A plain focus scroll moves no column, so the offset equals the camera difference and looks the same as before.
- With no window in both layouts, the strip is drawn at rest.
- An unchanged target camera starts no motion, so a reorder that does not scroll still pops.

Evidence (model code, 2026-12-16, 960 px viewport, half-width columns a b e f, f focused): closing a leaves f at x 507 before and after, while the camera goes 960 to 480. The camera difference draws f at 27 on the first frame and slides it back. The held-window offset is 0.

Amended 2026-12-16 (user, on F-2 of RV-213, "yeah"): space shown past the strip's end while a slide runs is accepted, and the starting offset is not limited. It appears when the held window itself moves far along the strip (`demote`, `promote`, a swap that wraps round) or when the last column closes. Considered with it: easing the camera's own position, as DEC-329 first had it. That hides the gap for `demote` but not for closing the last column, and it brings back the jump when an off-screen column to the left closes.
