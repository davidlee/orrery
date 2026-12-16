`presented-cell` is the cell the coming pass is for; it changes the moment a command switches context, before anything is drawn. `wm-rendered-cell` (`src/wm/wm.lisp:160`) is the cell `render` last put on screen; only `render` writes it (`src/wm/wm.lisp:665`). They disagree between a context switch and the next render — `t/context.lisp:290` asserts that window.

Keeping both costs nothing new: `wm-rendered-cell` already exists as one slot on the WM struct holding a reference to the cell, written once per render. No tree, plan or geometry is copied, and nothing is threaded.

Folding the drawn fact into the presented one is not cheap. `drag-start-site` (`src/wm/drag.lisp:57`) refuses unless the presented cell is the drawn cell, and separately requires `plan-current-p`, which compares a plan against the named cell's own current inputs (`src/model/plan.lisp:884`). Plan freshness cannot stand in for the drawn cell: after a switch, the newly presented cell's stored plan is current for its own inputs, so a pointer path relying on freshness alone would act on a layout the user never saw. The drawn fact is what makes the refusal possible, which is the behaviour the user wants kept.

`press-strip` (`src/wm/seat.lisp:129`) guards the same mismatch by a different mechanism and does not read `wm-rendered-cell`: each strip records the cell it was drawn from, and a press is dropped unless that recorded cell is still the presented cell. The research note that listed it as a reader of the drawn fact is corrected.

Under IMP-114 the drawn fact becomes the composed display, and the guard reads as: is what I see what I am about to act on.

Note 2026-12-16 (SL-035 reconcile, RV-222 F-1): the drawn fact is now `wm-rendered-layers`, the `(cell . layer)` pairs the last render drew, compared with `shown-layers`. A comparison of cells alone would miss a tier hidden or shown. The decision stands: the drawn display and the one the coming pass presents are two facts.
