# IMP-214: toggle-floating on a group in a pin or a pad acts on the selection, not only the focused window

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by SL-045's audit (RV-276), 2026-12-21.

## Observed

With the keyboard on a pin or a pad, `toggle-floating` moves the focused window alone into
the current context and tiles it, whatever is selected (`toggle-selection-floating`,
`src/commands/commands.lisp`). Run in a test WM: the pins float `(share-h () a b c)`, the
whole container is outlined, the keyboard is on `a`. After the press `a` tiles in the current
context, and the pins keep `(share-h () b c)`. Nothing is said.

This is what DEC-278 (a pad's window tiles in the current context, as a pin's does) and the
docstring say. They were written when an overlay held only plain floats. Since SL-045 a group
in a pin or a pad is ordinary, and `pin`, `unpin` and the sends act on the selection
(DEC-393). Outside an overlay `toggle-floating` does too.

Until then: `unpin`, then `toggle-floating`, tiles the group as one (DEC-396).

## Wanted

With a whole floating container selected in an overlay, `toggle-floating` moves it into the
current context and tiles it as one container. One window behaves as today. To settle: part
of a container (refuse, as DEC-394 does?), and a group some of whose windows another overlay
also holds (`other-overlay-holding` checks one window).

The pieces exist: `move-floating-items`, then `toggle-floating-in-context`. DEC-278 needs an
amendment.
