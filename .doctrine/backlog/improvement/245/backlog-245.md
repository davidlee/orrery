# IMP-245: The feed carries how long a focus and a context lasted

From RFC-012 ("Timely notice"; the user's position of 2026-12-26). A
subscriber that wants to choose a moment needs to tell a focus one second
old from one an hour old. The feed has no time on the state it describes:
the model keeps most-recently-used order with no times, and an event's `ts`
is the instant of publication.

## Sketch (not agreed)

- The model stores the instant the current focus began and the instant the
  current context became current.
- `focus` and `context_switched` carry how long the state they replace
  lasted.
- The snapshot carries `since` for the focus and for the current context,
  so a client that connects late can compute the same.

## Open

- Which clock. `ts` is wall time; a duration wants the monotonic clock.
- Whether a restart of orrery resets `since` or the restart state carries it.
- Whether each window also carries when it was last focused. IDE-020
  (activity-driven window order) would use it.
- A lock, or a layer taking the keyboard, reads as no focus. Does that end
  a linger or pause it? See IMP-246.

- From IMP-246: whether orrery also publishes the instant of its last
  pointer or bound-key interaction, as a coarse sign of presence.

The findings here are a delegate's report of the source, not checked.
