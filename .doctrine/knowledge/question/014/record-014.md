Chrome is one list, painted in plan order, and nothing orders it globally. A bar
built after a float therefore covers the float's ring band where the two meet.
SL-024 introduced bars that fill their whole reserve and abut their neighbours,
so the overlap is now ordinary rather than a corner case.

The question the design does not answer: where a ring meets an adjacent bar, does
the ring pass under it (the bar is on top) or over it (the ring is on top)? The
user settled the neighbouring case for a *tiled* item: the focused item's outer
ring covers the top of the bar below it, while the item's own 1px inner border
does not widen its rectangle (DEC-241, SL-024 sec-02). Whether a **float's** ring
follows the same rule, and whether the answer is a stacking rule for chrome or a
paint order per surface, is open.

SL-024 PHASE-07 recorded it as a gap rather than fixing it silently; the fill
oracle cannot see it, because it compares chrome boxes with each other and a ring
under a bar is not an overlap of two boxes. For reconcile.
