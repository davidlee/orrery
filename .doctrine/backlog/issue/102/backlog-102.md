# ISS-102: group-right and its like signal an error when a whole embed is selected and the neighbour holds that embed

Older than SL-058; the same at 5c255043. Found by its audit (RV-329, reviewer C3).

Select a whole embed, and have beside it a container that holds an embed of the same context. `group-right`, `group-up` or
`group-down` then signals "No group member may lie inside another" (`src/model/tree.lisp`, near `tree-group`) where it should do
nothing or refuse with a message. The error is contained and nothing changes.

## Resolution (2027-01-02)

Cause: `group-partner` (`src/model/neighbour.lisp`) looked for the selection among a container's windows. A container's windows
leave out its embeds, so a tab group or a folded container that held the selected embed passed as apart from it, and became the
partner. It now looks among the leaves, which include embeds.

A whole embed therefore does as a window does in its place. In a tab shared with a window, it groups with that window. Where the
neighbour is found through a folded container that holds the embed too, nothing happens, silently, as GROUP documents. No refusal
message was added: a window gets none there either.
