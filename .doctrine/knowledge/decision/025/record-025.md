Decided in SL-004 design (inq-hint, lifetime option B; user assent 2026-12-04). Elaborates ADR-004 §4's pending insertion hint.

Value: (target window, side), side one of :left, :right, :top, :bottom.

Consumption is a pure layer 1 decision: tree-insert gains the position (:beside target side). It asks the target's container P the 'beside' question of DEC-024.

- P answers a position: the new window is inserted there; no container is made (share-h a b c, hint (b, :right) gives a b NEW c). This is i3's behaviour.
- P answers nil: the target is replaced by a new container holding the target and the new window, in the order the side gives. The container takes the target's place and weight; its two children have weight 1. Its rule follows the side: share-h for :left and :right, share-v for :top and :bottom.

Lifetime: one shot. The hint applies only if its target is the focused window when the new window arrives; otherwise the new window is placed by *new-window-position*. Either way the hint is then gone. A new hint replaces the old one; there is no cancel command. No hook on focus changes: the check is made once, at the insert.

State: one slot on the cell, three writers: the split command sets it, adopting a window consumes it, removing its target from the cell clears it (in the same edit as the removal).

Deferred (user, 2026-12-04): once hints can be drawn on screen, reconsider a longer life (a hint that stays until its target is focused at an insert, or a timeout).

Rejected for now: the next new window always consumes the hint wherever focus is (A; a forgotten hint acts out of sight); an unused hint persists (C; nothing shows it).


Note 2026-12-04 (SL-005 design): SL-005 makes it possible to draw on screen, so the revisit trigger ('when hints are drawn') is in reach, but SL-005 does not draw the hint: it is a non-goal of that slice. The lifetime decided here stands until a slice draws the hint (IDE-004).