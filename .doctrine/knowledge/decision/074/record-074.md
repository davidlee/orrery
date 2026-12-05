Decided in SL-008 design (inq-4, option A; user assent 2026-12-05).

While a container is selected, window-level commands (move, swap, promote, resize, close, split, group) act on the focused window as now; their edit voids the selection (DEC-069). Focus moves (directional, next/previous, switch-window) also act as now; the anchor is no longer focused, so the selection voids. No window-level command gains a container variant in SL-008.

i3-style directional focus between containers at the selection's level is IDE-008.