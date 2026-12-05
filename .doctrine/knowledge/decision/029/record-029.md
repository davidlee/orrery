Decided in SL-004 design (inq-ancestor-target, option B; user assent 2026-12-04).

Focus is always a window, and set-rule and cycle-rule act on the focused window's container. In a nested tree the root's rule, the cell's overall layout, can become unreachable from the keyboard when every child of the root is a container.

One extra command, cycle-root-rule, passes the :root target of DEC-020. Containers between the root and the window's own stay unreachable by key; that needs three levels of nesting, and the REPL reaches them.

The general answer, a per-seat selection raised to ancestors (i3's focus parent), is deferred as IDE-004: it is state that must be drawn to be usable, and belongs with the swap cursor (IDE-002) and selection-then-rule grouping.

The other existing commands need no change on nested trees, to be stated as tests: swap-next, swap-previous and promote reorder within the focused window's container; resize climbs (DEC-028); overlay's active child is derived per container at any depth.


Amended (SL-004, 2026-12-04): correction to "the REPL reaches them". The REPL reaches the root by `:root`, and any other container only through a window child. A container below the root whose children are all containers needs a hand-written tree edit.



Note 2026-12-05 (SL-008 reconcile, RV-041 F-8; user reply "agreed"): amended. The consequence "intermediate ancestors stay unreachable by key" is superseded: select-parent (Super+i) reaches every ancestor up to the root through the seat selection (DEC-064, DEC-080). cycle-root-rule stays as a shortcut.
