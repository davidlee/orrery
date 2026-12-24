The user chose ordinary departure for all three cases on 2026-12-11, and made two things explicit that the existing rule alone gets wrong.

**Per seat, and drawn first.** A departure is resolved for each seat separately: take the next window that seat remembers which is actually *drawn* in the seat's active tier. Only when none is drawn there does the pointer return to the base, which then takes the first window it remembers that is drawn there, or clears focus. The drawn-ness test is the substance of the answer rather than a detail: a pin tier can draw a window the seat has never focused, so a rule triggered by the tier becoming empty would miss the case where the tier still draws something this seat has no history for — the pointer would keep the keyboard on a tier whose drawing the seat has nothing to do with.

**Unpin into the current context, spelled out.** That case has two existing outcomes and they must not be flattened. A window that arrives in the base takes focus as any `MOVE-TO-CONTEXT` arrival does; the resolution happens after the pin occurrence is detached and while the base occurrence is the drawn one, so the focus action names the occurrence that survives. A window the base already holds is detach-only under DEC-255, and the ordinary departure fallback runs instead.

Nothing here adds focus-on-open: `pin` and `unpin` move windows, and focus moves as it does for a move. SL-030 owns focusing a pad when it is summoned.



Amended 2026-12-12 (SL-029 design review, RV-122 F-1; the user agreed). The rule that a fallback lands on a *drawn* window is guaranteed for the primary seat only, because the layout follows that seat's history (`DEC-008`). A second seat still falls back per seat, through the windows it remembers, but the layout may be hiding the one it lands on.



Extended 2026-12-14 (SL-030 design, user agreed): a pad that is hidden or replaced while it holds a seat's focus is a departure under this rule, resolved by its second half. DEC-284 records the mechanism.
Amended 2026-12-15 (SL-030 reconcile, user ruling): unpinning a window the base already holds is still detach-only, but the keyboard follows the window into the base when the base presents it (`with-overlay-focus`); it never follows into another overlay. Detaching a window from a pad is not a pad operation and runs no departures.


Amended 2026-12-19 (SL-041 reconcile, user agreed; DEC-361): departures apply to any pending gesture, a window switch or a reach step (DEC-284 gives the preview rule).



Amended 2026-12-24 (SL-054 reconcile, RV-306 F-8; user agreed; DEC-472): "or clears focus" gains a step before it. A seat that remembers nothing drawn in the base takes the window the base shows, recorded last in its history; focus is cleared only when the base shows no open window.
