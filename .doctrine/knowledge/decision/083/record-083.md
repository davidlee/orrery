Decided in SL-008 design review (operator question 1, option B; user reply "B", 2026-12-05). Refines DEC-069.

DEC-069's check (the selection's window is focused, and the cell's tree is eq to the stored tree) lets a selection revive when focus leaves its window and returns with no tree edit. This adds a third condition: the seat's stored focus history is eq to the history the selection was taken or last acted under.

`history-raise` conses a new list on every `focus-window`, even for the window already focused (src/model/focus-history.lisp:10-15; src/wm/seat.lisp:39-43). Its writers are adoption, the focus commands and the switch commit, none periodic. So any focus change voids the selection for good, and nothing revives it.

The check reads the stored history (`seat-%focus-history`), not the effective history, so a pending switch (DEC-058) does not by itself void it; the window-is-focused condition still applies against the effective history. The stored history joins the private representation (DEC-064). select-parent, select-child and commands acting through the selection store the current history with the tree.
