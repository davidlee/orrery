`focused-neighbour` (`src/commands/commands.lisp`) is shared by the `focus-<direction>` and `group-<direction>` commands. When one of them must see a different candidate pool, do not change the pool: pass a keyword from the caller whose answer is meant to differ, and pin both answers in one fixture.

The worked case is DEC-250 / SL-027. A folded **container**'s `:strip` bar is a plan entry standing for `(active-window subject plan)` — the window a press on that strip focuses — admitted by `:into-folds`. `focus` opts in; `group` does not, because grouping with the fold's *active window* would pull one tab out of its group. The correct group answer (move the container as a unit) needs `tree-group` to take containers — IMP-138.

Two shapes that keep this honest:

- the fold entries live in `folded-container-rects`, appended by `plan-neighbour`, **not** in `plan-item-rects` — so the origin a direction is measured from is untouched, structurally, and a hidden starting window still measures from its placement;
- a `:strip` press and the picker's entry resolve through one function (`bar-window`, beside `window-bar`), so a press and a key cannot disagree about which window a strip names.

A folded **leaf** needs none of this: its strip's subject is the window itself, so `window-bar` finds it and it is already an item. The gap was only ever "a fold whose subject is a container".