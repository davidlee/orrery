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
