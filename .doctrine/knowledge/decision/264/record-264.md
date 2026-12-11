The user chose options A and C together on 2026-12-12 ("A (+ C)").

**Extended commands.** `switch-window` and `focus-last` range over every window drawn, in most-recently-used order. `focus-other-layer` cycles tiles, then floats, then pinned, so it reaches a pin the seat has never focused. Directional focus stays within its layer.

**One new command** toggles the keyboard between the pinned tier and the base. Its name and what it does with nothing pinned are for the design.



Amended 2026-12-12 (SL-029 design review, RV-122 F-3; the user agreed). "Every window drawn" is narrowed: `switch-window` and `focus-last` cover the windows of the shown cells that the seat remembers. That includes one its layout is hiding, which choosing reveals, and leaves out one the seat has never focused or been given, as both do today.
