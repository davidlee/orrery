# IMP-261: A new dialog takes the size its client chooses

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Split from IMP-091 (user, 2026-12-28). Until this is done a new dialog opens at a size
orrery picks (IMP-260).

## Evidence (2026-12-29)

A probe ran real clients under orrery on a headless river, and proposed 0 by 0 to each: four
`zenity` 4.2 dialogs, three `yad` 15 dialogs and `foot`. None had a parent.

- **Being told it is tiled does not stop a client choosing.** All seven dialogs chose the same
  size with the four tiled edges set and with none (message 300x223, file chooser 857x326).
  Only `foot` differed: 700x500 tiled, 693x494 not, rounded to its cell grid. So
  `greet-window` stays as it is, and DEC-191's question has its answer for these clients.
- **The size holds.** Each client kept its size when that size was proposed back to it.
- **The answer is quick**: 1 to 51 ms after the proposal.
- `dimensions_hint` is 0 on every axis when the window is announced. The real one comes with
  the first `dimensions`, so it cannot give the size any earlier.
- River shows nothing of a window before its first `dimensions` (protocol, and
  `Window.renderFinish`). orrery draws some chrome on shell surfaces of its own, which river
  does not hide with the window.

Not tried: Qt, Firefox or Electron dialogs, or one with a parent.

## Sketch (proposed 2026-12-29, not agreed yet)

1. A new dialog with no remembered box is marked as awaiting its size. While it is marked,
   orrery proposes 0 by 0 and plans the dialog as not visible, so no frame of the wrong size
   is drawn. It still takes the focus.
2. The first `dimensions` ends the wait. The dialog's box becomes that size plus its frame,
   centred on the parent and moved inside the area as IMP-260 does (`centred-float-box`). A
   client larger than the area is held to the area.
3. From then on it is an ordinary float that fills its box.
4. If the user moves, resizes or tiles the dialog before the answer, the wait ends and the
   user's choice stands.

A dialog with a remembered box opens at that box, as now.
