# IMP-263: Dialogs wear no orrery title bar

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Split from IMP-091 (user, 2026-12-28). The user is inclined not to show title bars on
dialogs. To be decided last, once dialogs float and can be seen.

## Sketch (proposed 2026-12-28, not agreed yet)

A window that floated as a dialog (IMP-260's predicate) wears no ordinary title while it
floats, whatever `:title-bars` says. Tiled, it has one like any other window. A minimised one
still shows its folded strip, or it could not be restored with the pointer.

What a dialog loses: dragging by the bar (the modifier drag still works), double-click to
minimise, and its name on screen. The ring still shows the focus.

It also removes the double title on dialogs whose client draws its own header. That can still
happen on other windows: river's `decoration_hint` event says when a client supports only its
own decorations, and orrery does not read it (DEC-046). No item is filed for that.
