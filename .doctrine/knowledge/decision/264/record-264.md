The user chose options A and C together on 2026-12-12 ("A (+ C)").

**Extended commands.** `switch-window` and `focus-last` range over every window drawn, in most-recently-used order. `focus-other-layer` cycles tiles, then floats, then pinned, so it reaches a pin the seat has never focused. Directional focus stays within its layer.

**One new command** toggles the keyboard between the pinned tier and the base. Its name and what it does with nothing pinned are for the design.



Amended 2026-12-12 (SL-029 design review, RV-122 F-3; the user agreed). "Every window drawn" is narrowed: `switch-window` and `focus-last` cover the windows of the shown cells that the seat remembers. That includes one its layout is hiding, which choosing reveals, and leaves out one the seat has never focused or been given, as both do today.


Amended 2026-12-19 (SL-041 reconcile, user agreed; DEC-357, DEC-358): `active-cell` follows a pending candidate's cell only when the candidate is not suppressed there; otherwise it keeps the seat's stored cell, so previewing a window minimised in the pinned cell leaves the keyboard where it was until release. The switcher offers minimised windows (resolved through `showing-cell`); `focus-last` passes over a suppressed or stale offer.
