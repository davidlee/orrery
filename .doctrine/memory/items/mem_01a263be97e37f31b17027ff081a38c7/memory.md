In orrery's `*root-keymap*` (`src/commands/commands.lisp`):

- `Super+Left/Right/Up/Down` → `focus-*` → `focus` → `focused-neighbour` → `plan-neighbour` (`src/model/neighbour.lisp`): geometry over the published plan's visible items.
- `Super+Shift+Left/Right/Up/Down` → `move-*` → `move` → `tree-move` (`src/model/direction.lisp`): the layout tree, via each rule's `:step`/`:beside`/`:entry` handlers.

The user says "movement" for the Super+arrow keys, i.e. **focus**, not `move`. This cost a whole session: ISS-036 was filed and fixed against `tree-move` while the user was pressing `focus-down`; the live complaint is IMP-135 (directional focus onto a container strip).

Before changing anything on a directional-navigation complaint, establish which of the two paths the press runs. Ask, or read `*root-keymap*`, and do not infer from the phrase "move"/"movement".