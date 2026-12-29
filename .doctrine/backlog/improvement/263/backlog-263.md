# IMP-263: Dialogs wear no orrery title bar

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Split from IMP-091 (user, 2026-12-28). The user is inclined not to show title bars on
dialogs. To be decided last, once dialogs float and can be seen.

## Sketch (agreed 2026-12-29, with a setting)

A window with a parent wears no ordinary title while it floats alone, whatever `:title-bars`
says. Tiled, or inside a floating container, it has one like any other window. A minimised
one still shows its folded strip, or it could not be restored with the pointer.

- **The test is the parent, not `*new-window-floats-p*`.** That function is asked as a
  window is placed, not for every plan. An app the config floats by name is an ordinary
  window, and keeps its title.
- **Nothing is stored.** `plan-inputs` gathers the untitled windows from `window-parent`, as
  it gathers what `dialogs-above` keeps above a parent, and `shown-float` leaves out their
  title. A dialog whose parent closes gets a title.
- **A setting of its own** (user): the style's `:dialog-title-bars`, off by default, counts
  only while `:title-bars` is on. A third state of `:title-bars` was the alternative. It was
  not taken: the per-context toggle would need two presses to turn titles off, and the saved
  per-context value would change type.

What a dialog loses: dragging by the bar (the modifier drag still works), double-click to
minimise, and its name on screen unless its client draws one. The ring still shows the focus.

What it gains: no double title where the client draws its own header, and a dialog as tall as
the area no longer has its title off the screen (a gap recorded in IMP-260).

A double title can still happen on other windows: river's `decoration_hint` event says when a
client supports only its own decorations, and orrery does not read it (DEC-046). No item is
filed for that.

**Known gap: a restart of orrery.** River sends a window's parent only when it differs from
what it last sent, and does not send it again to a new window manager
(`Window.manageStart`, read, not run). A dialog open across a restart would so have no
parent: it would get a title, and IMP-260's stacking above its parent is lost already. Either
river's fork sends it for a new object, as it does the size hints, or orrery saves it.
Proposed: leave it, as dialogs are short-lived.

## Outcome (2026-12-29)

Built as sketched. A window opened beside an untitled dialog has room for its own title
(`opened-float-box`). Not checked: a live session. The restart gap above is left as it is.
