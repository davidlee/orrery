# IMP-047: Container selection: select a window's parent and child (i3 focus parent/child), drawn as a frame

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Promoted from IDE-004 (user, 2026-12-05). Wanted before IMP-005: daily use
needs every container reachable by key.

## Problem

Focus is always a window. Container-level commands (set-rule, cycle-rule)
reach only the focused window's container, plus the root through
`cycle-root-rule` (DEC-029). Containers in between are unreachable by key.

## Scope

- A per-seat selection, defaulting to the focused window.
- `select-parent` raises it one level (i3's `focus parent`); `select-child`
  lowers it back toward the focused window.
- Container-level commands act on the selection when it is above the window.
- The selection is drawn: a frame around the selected container (SL-005's
  pipeline; DEC-037's ring stack has a slot).
- When the selection resets (focus change, tree edit that removes the
  container) is part of the design.

Out of scope: extending the selection across windows and grouping it
(IDE-007).

## Open design questions

- Representation: `(window, levels up)` through DEC-020's target resolver
  ("N levels above this window"), or a container id, which needs IMP-029.
  The first avoids ids; it must define what happens when an edit changes the
  window's depth.
- Design alongside the insertion hint's lifetime (DEC-025) and the swap
  cursor (IDE-002), as IDE-004 asked: all three are drawn cell state that
  names a place in the tree.
