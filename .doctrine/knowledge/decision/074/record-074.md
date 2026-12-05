Decided in SL-008 design (inq-4, option A; user assent 2026-12-05).

While a container is selected, window-level commands (move, swap, promote, resize, close, split, group) act on the focused window as now; their edit voids the selection (DEC-069). Focus moves (directional, next/previous, switch-window) also act as now; the anchor is no longer focused, so the selection voids. No window-level command gains a container variant in SL-008.

i3-style directional focus between containers at the selection's level is IDE-008.



Note 2026-12-05 (SL-008 reconcile, RV-041 F-8; user reply "agreed"): correction. split is not a selection-voiding command: it sets the insertion hint, edits no tree and moves no focus, so DEC-069's check still passes and the selection is kept (test split-keeps-the-selection). The other listed window-level commands void it as stated.
