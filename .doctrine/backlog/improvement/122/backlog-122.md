# IMP-122: move-to-context returns a stop: a destination that already holds the window is said, not silent

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-09 from RFC-004's composition with RFC-003 (`rfc-004.md`,
§ "Open: how this composes with RFC-003"). Agreed by the user as a small item
to land before IMP-114. A ruling on the path, not on the ideal.

## Why

`move-to-context` (`src/wm/context.lisp`) has four ways to do something other
than move, and they answer differently (RFC-004 T9's audit, case 3):

| case | today |
|---|---|
| destination is the source | silent, nothing changes |
| the window is unattachable | `refuse` |
| the source does not hold the window | `refuse` |
| the destination already holds the window | silent, and a different outcome: detach from the source only |

The last is the hazard. The window leaves the source and arrives nowhere new;
if the destination is not shown, it leaves the screen. IMP-114 makes this
function the mechanism of pin, unpin, send to a pad and restore from a pad, so
"the destination already holds it" becomes an ordinary case, and a spill
towards another cell (T9) meets it too.

## Sketch (not agreed)

- `move-to-context` returns a stop in the shape `tree-move` returns since
  ISS-029: nil when the move was made, else the stage that stopped it and what
  it lacked. The detach-only branch reports the outcome it took.
- Whether detach-only stays the outcome, or becomes a stop that changes
  nothing, is a behaviour question for the user. Decide it by trying it.
- `move-container-to-context` beside it: same treatment or a stated reason not.

## What it triggers

This is the second operation to return an account. The user's ruling on T9's
dispute 3 said to revisit, at that point, whether `edit-tree`'s boundary should
carry an account itself, where today each caller carries its own.

## Ruling, 2026-12-10 (RFC-003 review)

- **Detach-only is the outcome unpin wants.** A move into a context that already
  holds the window detaches from the source and arrives nowhere new: the window
  leaves the pinned context and keeps its occurrence in the current one. The
  sketch's "a stop that changes nothing" would delete the behaviour unpin
  depends on. What the stop must say is which of the two it did — *nothing
  happened* versus *detached here, arrived nowhere new*.
- **The hazard is narrower than the item says.** Detach-only loses the screen
  only when the destination is not shown. A pad and the pinned context are not
  in the sequence, so they are where it bites; a move between two sequence
  contexts leaves the window on the current cell anyway.
- **A floats-only destination refuses a tiled arrival.** A pad or pinned context
  shows floats only (IMP-114), so moving a *tile* into one would put a window
  where nothing draws it. `move-to-context` reads the destination's layer and
  refuses a non-floating arrival there. That is the data-boundary half of
  IMP-114's ruling, and no command should be able to route around it.
- **The pin command floats, then moves.** A pin or send on a tiled window floats
  it in the source context first, then moves the float (user, 2026-12-10). The
  primitive needs no branch for that: `toggle-floating-in-context` plus
  `move-to-context` is a config command, so neither this item nor IMP-114 ships
  it. What lands here is the refusal only.

## Note, 2026-12-11 (ruling)

`DEC-255` settles the behaviour question this item left to the user: the
destination already holding the window stays detach-only, and the function
reports that it detached rather than moved. The stop shape is still this item's
to design — nil when it did the thing, else the stage that stopped it — with the
detach case naming itself, because it did something, just not the thing asked.

`unpin` reads that account: unpinning a window the current context already holds
is exactly this case, and the useful outcome is that the window leaves the
pinned tier and stays where it is shown.
