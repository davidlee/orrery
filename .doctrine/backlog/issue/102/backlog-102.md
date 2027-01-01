# ISS-102: group-right and its like signal an error when a whole embed is selected and the neighbour holds that embed

Older than SL-058; the same at 5c255043. Found by its audit (RV-329, reviewer C3).

Select a whole embed, and have beside it a container that holds an embed of the same context. `group-right`, `group-up` or
`group-down` then signals "No group member may lie inside another" (`src/model/tree.lisp`, near `tree-group`) where it should do
nothing or refuse with a message. The error is contained and nothing changes.
