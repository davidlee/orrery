# ISS-051: A seat that leaves an overlay for a context it never focused in has no keyboard window, though open ones are shown

Found by SL-036's first checkpoint review (RV-240, F-3). The hole is older than that slice.

The keyboard of a seat in a context is the first window of its own history there (`keyboard-focus`, `seat-focus`). A seat that has never
focused a window in the current context has no history, so its keyboard is on nothing although the context shows open windows. It shows
with a second seat: it focuses a pad's or a pinned window only, then the pad is hidden, or its last open window there is minimised.

The default keys for next, previous and the other layer all start from a focused window, so they do not help; a click does.

Decided (user, 2026-12-17): a seat without a history in the context takes the context's active window, the layout's own answer.
SL-036's design says only that "the keyboard is back in the current context". Not built in SL-036: the hole is older than that slice.
