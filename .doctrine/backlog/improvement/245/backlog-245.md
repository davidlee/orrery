# IMP-245: The feed carries how long a focus and a context lasted

From RFC-012 ("Timely notice"; the user's position of 2026-12-26). A
subscriber that wants to choose a moment needs to tell a focus one second
old from one an hour old. The feed has no time on the state it describes:
the model keeps most-recently-used order with no times, and an event's `ts`
is the instant of publication.

## Sketch, 2026-12-26 (proposed, not agreed)

Read in source: `publish-state` (`src/wm/restore.lisp`), `focus-fact`,
`focus-events` and `context-switched-events` (`src/model/events.lisp`), the
two clocks (`src/wm/wm.lisp`).

```
  publish-state:  old ──┐
                        ├─ stamp (pure) ─▶ new, with since ─▶ subscribers
        new, instant ───┘
     keyboard differs?  since = instant   : since = old's
     current differs?   since = instant   : since = old's
```

- A pure function in the model stamps the new snapshot from the old one and
  an instant. `since` is carried while the fact is unchanged, so two equal
  states stay equal and nothing new is published.
- Snapshot: `focus.since`, and `since` on the current context.
- `focus` and `context_switched` carry `lasted`, milliseconds: the new
  `since` less the old one.
- A linger is a linger of the whole focus fact: window, context, layer,
  locked. A lock ends one and begins its own, so the unlock says how long
  the session was locked. So does a launcher: two seconds in a picker
  restart the linger on the window behind it. A watcher that wants
  attention to a window sums the pieces; orrery does not guess.
- Wall clock, the clock `ts` is on, so that `since + lasted` is the next
  `ts`. A step of the system clock shows in `lasted`. Stated as a limit.
- A restart of orrery begins every linger again. The snapshot's `restored`
  already tells a subscriber so.
- Tests are pure: the stamp, and the two events, in `t/events.lisp`.
- `docs/control-socket.md` gains the fields.

## Open

- `ts` is taken by each subscriber's own read of the clock, a moment after
  the stamp. One instant per publication, read once and used for both,
  would make them agree exactly.
- Whether a spec governs the feed's fields (SL-033 built it); if so the
  change goes through a revision.
- Whether each window also carries when it was last focused. IDE-020
  (activity-driven window order) would use it. Not in this item.
- From IMP-246: whether orrery also publishes the instant of its last
  pointer or bound-key interaction, as a coarse sign of presence. Not in
  this item.

The premise (no times in the model) is a delegate's report.
