# IMP-246: The feed carries the session's lock state

From RFC-012 ("The user's position on the feed"). River tells the window
manager when the session locks and unlocks (`session_locked`,
`session_unlocked`, handled in `src/river/river.lisp`). Orrery does not
publish it. A subscriber cannot tell "the user is away behind a lock" from
"no window has the focus".

## Sketch (not agreed)

- The snapshot carries `locked`.
- A change publishes an event of its own.

## Open

- The `focus` event already has a `locked` field, which a delegate's report
  describes without saying what it means. Read it first: this item may
  already be half done, or the name may be taken.
- Whether orrery also publishes the instant of its last pointer or bound-key
  interaction, as a coarse sign of presence. Typing rate is not available to
  orrery (river reports bound keys only) and stays with Panopticon.

Related: RSK-015 (a socket request runs while the session is locked).

## Closed 2026-12-26: already provided

Read in source (`src/model/events.lisp` `focus-fact`, `src/wm/restore.lisp`,
`docs/control-socket.md`): the `focus` fact carries `locked`, true while the
session is locked, in the snapshot and in every `focus` event; a change of
the field alone publishes the event. The premise of this item was a
delegate's misreading, repeated without checking.

Two things remain, neither of them this item:

- Panopticon's orrery adapter keeps only the focused window and context, so
  a lock reaches SATAN as "no window". The repair is in Panopticon.
- The documented limit stands: at a lock, `focus` can name a window with
  `locked` false until river reports the lock screen on every output.

The second open point (an instant of last interaction as a coarse sign of
presence) moves to IMP-245.
