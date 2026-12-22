# IMP-167: A window floated from a wide column gets a box no wider than the screen

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

Resolved as done. Evidence: `lifted-run-box` now clamps each box extent to the area (`fitted`: `(if (> extent 1) (list 0 1) ...)`, src/model/plan.lisp, lifted-run-box) [read]; `lifted-box` (plan.lisp:1165) → `box-of-placement` [read]; test `a-run-longer-than-the-screen-floats-no-wider-than-it` asserts width 1 for a 2-screen run (t/floating-containers.lisp:355-361) [read]; `clamped-tile` (plan.lisp:1235) still only moves, but the lift caps it [read].

A window that floats takes the box of the tile it leaves (`lifted-box`, `src/model/plan.lisp`). The float clamp
(`clamped-tile`) moves a box and never resizes it. So a window floated from a column wider than the screen area
floats wider than the screen.

Run for SL-034's audit (RV-207 F-5), area 1920x1080, default style:

| column width | float's width | float's x |
|---|---|---|
| 1 | 1920 | 16 |
| 2 | 3840 | 16 |

Before SL-034 only a root `:width` set from the REPL could do this. Now `grow-right` can, up to a width of 2.

Until this is done, the shrink commands resize the float.

Open: limit the box at the lift only, or wherever a float is placed. A float that the user made large on purpose should
probably stay so, which favours the lift.
