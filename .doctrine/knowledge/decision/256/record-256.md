SL-029's seam, settled with the user on 2026-12-11.

The read path today is one cell and one stored plan: `ARRANGE` replans `(PRESENTED-CELL WM)`; `RENDER` reads `(CELL-PLAN CELL)`, hides every live window the plan omits, applies chrome from the same plan and raises one list; `WM-DESIRED-CHROME` reads it again; `HIT-TILE` and the drag functions already take a plan as an argument. Nine sites read `PRESENTED-CELL`.

Three shapes were on the table. The plan-level composition chosen here; a `PRESENTED-CELLS` stack each reader loops; and composition confined to the two appliers. The last cannot work at all: input and chrome desires would never see the pinned tier, so a click on it would do nothing and `DEC-253` would have no read to hang on.

The choosing argument is that hiding already exists as plan absence (`DEC-094`), so a single composed plan inherits it, and the raise order stays the one pure list `DEC-182`'s note insists on. The cells stack writes the same walk five times, each with its own ordering rule, which is the shape `DEC-182` rejected for the raise list.

The cost is one seam change rather than five: `ARRANGE` gains a composition step after evaluating each visible tier, and the read sites take the display plan. `HIT-TILE` and the drag path need no change at all.



## Note, 2026-12-14 (SL-029 reconcile, RV-147 F-12)

Amended by DEC-267: the display is a stack of tiers and the topmost tier that holds a window owns it, in place of one joined plan with a drawn-above rule. DEC-270 amends DEC-267 in turn: a tier is a cell and one of its layers (tiles or floats), not a cell. PRESENTED-CELL keeps its meaning, as this decision says.
