# IMP-188: Shift held during a pointer drag flips its destination

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the user, 2026-12-20, during SL-040's live check: dragging a plain float's title
only moves the float, and there seemed to be no way to start a placing drag from it.
`Super+MouseRight` mid-drag does it (DEC-379), but it was not found, and in a plain
title drag it needs Super held, since river sends the WM no bare right press.

**Keep** the rule under the bars: a bar drags what it names, and the drag starts as
the kind of place that thing has. A plain float's title moves it (the user agreed).

**Change**, agreed by the user: Shift held during a `:move` inverts the destination,
read live as Alt is. Whole float: placed. Tile, or a window of a floating container:
floated. Alt still swaps, and wins when both are held (agreed by the user, 2026-12-20).

Sketch:

- `drag-watched-modifiers` adds Shift to Alt's bits (DEC-377's one mask).
- The destination read becomes FLOATING-P inverted by Shift, in one reader used by
  `placing-p`, `tile-drag-p`, `drop-proposal` and `frame-proposal`. Like Alt, Shift
  is never stored on the drag (DEC-371).
- `Super+Shift+MouseLeft` bound to `drag-under-pointer`, as `Super+Alt+MouseLeft` is
  (DEC-378); the press seeds Shift.
- `Super+MouseRight` mid-drag stays, as a toggle.
- Amends DEC-377, DEC-378, DEC-379; update `docs/pointer.md`.

**Prototype** in the user's `init.lisp`: `drag-to-other-layer` on
`Super+Shift+MouseLeft`, which calls `drag-under-pointer` then `drag-resize` (the
flip). Exported names only. It covers the start of a drag, not Shift pressed during
one. Retire it when this lands.

## Built 2026-12-20

As sketched, but the one reader is outside the model's predicates: `drag-as-held` gives
the drag as the held modifiers make it, and the WM asks `placing-p`, `tile-drag-p` and
`frame-proposal` of that (`held-drag`). Their signatures are unchanged, and the stored
drag never holds the inversion.

**Retire the prototype with the promotion, not later.** `drag-to-other-layer` starts with
the flip made, and Shift, still held from `Super+Shift+MouseLeft`, now inverts it back:
the two cancel, and the drag behaves as `Super+MouseLeft` until Shift is let go.
