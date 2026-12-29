Refines DEC-272. A cell's zoom starts, as today, from its active occurrence (the most recent window of the history with an entry, else the tree's active leaf, else the topmost float), which shows the zoom it resolves to by mark, else by its client's request. One more zoom persists: while the active occurrence is a float that is not fullscreen, the tiles' subject (the most recent tile of the history with an entry, else the active leaf) shows the maximised zoom it resolves to. No other zoom persists: a maximised float or a fullscreen window shows its zoom only while it is the active occurrence.



## Amendment, 2026-12-29 (user, from ISS-071)

The same reason now holds across cells. A window in a cell above the one with the focus
shows no zoom, fullscreen or maximised: it takes its ordinary box, keeps its mark, and
shows the zoom when it gets the focus. A client's own request waits in the same way. A
maximised pin beneath a focused pad keeps its zoom, for it covers nothing the keyboard is in.

The reverse is left as it was, by the user's ruling: a fullscreen window hides every layer
above it, a focused pin or pad too. Whoever wants those in view maximises the window instead.
