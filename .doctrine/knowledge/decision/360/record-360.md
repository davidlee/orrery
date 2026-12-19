While a directional candidate is pending, the next step is measured from the candidate's rect in the pool (DEC-359): its tab's rect, its strip or bar, or its window's item rect. The restored preview's placement is not the origin. With no candidate pending, the origin is the focused window's, as today (plan-neighbour).

In-strip stepping (IMP-183, user 2026-12-18) needs no rule of its own: adjacent tabs, and adjacent minimised bars, share an edge, so along the strip's axis the next entry's centre is nearer than anything past the container, and the existing strict / nearest-centre choice takes it. At the strip's end the step leaves to the nearest item beyond. Tests pin both; a special rule is added only if they fail.


Amended 2026-12-19 (SL-041 reconcile, user agreed): as amended by DEC-366 (steps measure on the cell's plan evaluated without the preview), DEC-370 (every step measures from its subject's pool entry; with nothing pending, the focused window's) and DEC-391 (along a tab bar's axis, that bar's tabs first).
