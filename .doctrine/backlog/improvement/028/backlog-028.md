# IMP-028: Swap the focused window with any other window, across containers (last focused, or a marked window)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the SL-004 design inquiry (user, 2026-12-04).

`tree-swap` exchanges a window with a sibling. A swap of two windows in
different containers, each taking the other's place and that place's weight,
lets the user move a window between panes without changing either pane's
size or count: for example between the left and right stacks of a centred
master built as `share-h(share-v, master, share-v)`, where a directional swap
would have the master in the way.

The second window needs a designator. Two candidates: the previously focused
window (the seat's focus history; needs nothing new), or a marked window
(the swap cursor, IDE-002).

With SL-004's lineage (DEC-023) the edit is small: two replacements on values.
