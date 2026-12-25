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
  the session was locked.
- **Continuation (the user's proposal, 2026-12-26).** A return to the same
  fact within a margin, say 15 seconds, continues the linger it left:
  `since` is the earlier one. Two seconds in a launcher, or a glance at
  another window, then do not restart it. The snapshot remembers the one
  fact before the current, with its `since` and the instant it was left.
  The margin is a variable; no test depends on its default.
- On a `focus` event `since` is normally the event's own instant. An
  earlier `since` is how a subscriber sees a continuation; no further field.
- `lasted` is the instant of leaving less the `since` of what was left, so
  a continued linger counts its short gap.
- The same rule for the current context.
- Wall clock, the clock `ts` is on, so that `since`, `lasted` and `ts` are
  on one scale. A step of the system clock shows in `lasted`. Stated as a limit.
- A restart of orrery begins every linger again. The snapshot's `restored`
  already tells a subscriber so.
- Tests are pure: the stamp, and the two events, in `t/events.lisp`.
- `docs/control-socket.md` gains the fields.

## Open

- One fact back, or a time of leaving per window. One back covers a
  launcher, a lock and a glance; it misses A, B, C, A inside the margin.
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

## Built 2026-12-26

The user agreed the sketch with a 15 second default and one fact of memory
("a real limitation but still probably solves the 80% case").

- `next-linger`, `linger-lasted`, `stamp-lingers` in `src/model/events.lisp`,
  pure. A snapshot has a `lingers` slot, which `snapshot-equal` does not
  compare; `publish-state` stamps it.
- `snapshot-with` moved from the test fixtures into the model, since the
  stamp needs it.
- Wire: `focus.since`; `lasted` on the `focus` event; `since` and `lasted`
  on `context_switched`; `current_since` in the snapshot. The sketch said
  "`since` on the current context": it is a field of the snapshot, not of
  the context item, which every context shares.
- `orrery:*linger-margin*`, milliseconds, default 15000; in the perturbation
  table.
- `docs/control-socket.md`: the fields and a section "How long".
- No spec lists the feed's fields (SPEC-001 does not), so no revision.

Order of work, plainly: the tests and the code were written together, not
red first. The new tests were never seen to fail.

Left open: one instant per publication for `ts` and the stamp (they differ
by the time between two reads of the clock); a time of leaving per window;
the instant of last interaction.

Consumers: Panopticon's adapter and `orrery.el` read fields by name
(reported, not run against this build). Neither uses the new ones yet.
