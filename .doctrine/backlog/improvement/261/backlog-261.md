# IMP-261: A new dialog takes the size its client chooses

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Split from IMP-091 (user, 2026-12-28). Until this is done a new dialog opens at a size
orrery picks (IMP-260).

## What is known

- River says a client's own size only after orrery proposes 0 by 0, which lets the client
  decide; the answer comes in a later `dimensions` event. So the size is not known when the
  window is placed.
- `dimensions_hint` gives a minimum and a maximum. Where the two are equal, that is the size,
  known at once.
- Every window is told that it is tiled on all four edges (`greet-window`). DEC-191 left to
  IMP-091 whether a float still is. Not known: whether clients that are told so still choose
  their own size when 0 by 0 is proposed. Try it with real clients before the design.

## Sketch (proposed 2026-12-28, not agreed yet)

Propose 0 by 0 to a new dialog, once. When the client answers, store a box of that size with
the same centre. From then on it is an ordinary float, which fills its box. A dialog that
has been moved or resized before the answer keeps the user's box. Open: whether the window is
shown before the answer arrives.
