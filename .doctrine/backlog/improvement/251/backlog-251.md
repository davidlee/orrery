# IMP-251: The feed says when the user goes idle and comes back

From RFC-012 question 11 (who owns which signal). `lasted` and `since`
(IMP-245) cannot tell three hours of work in a window from three hours away
from the desk.

## What is known (read in river's source, 2026-12-26, at 27cfd29)

- River creates wlroots' idle notifier and feeds it input activity
  (`river/InputManager.zig`, `river/Seat.zig` `handleActivity`), and tells it
  of idle inhibitors (`river/IdleInhibitManager.zig`).
- The global is hidden only from clients in a security context
  (`river/Server.zig` `blocklist`), so orrery should be able to bind it.
  Inferred, not tried.
- A client asks for a timeout and hears `idled` and `resumed`. It reads no
  keys and needs no `input` group.
- `ext_idle_notifier_v1` version 2 has two requests: one that treats an idle
  inhibitor (a video playing) as activity, and one that ignores inhibitors.
- River asks for no manage sequence after an idle event, and orrery publishes
  only at the end of one. The handler must ask for it.
- No spec lists the feed's fields (IMP-245 checked), so no revision.

## Sketch, 2026-12-26 (proposed, not agreed)

```
  river: idled / resumed
        │  post to the mailbox, with the instant; ask for a manage sequence
        ▼
  wm: idle slot ─▶ snapshot ─▶ next-linger (IMP-245) ─▶ `idle` event
```

- **Bind.** `ext_idle_notifier_v1`, optional as `wp_viewporter` is
  (`src/session/session.lisp`), released in `tear-down`. Without it `idle` is
  null and no event is sent.
- **Ask.** One notification for the primary seat, once its `wl_seat` is bound
  (`src/wm/seat.lisp`). The timeout is a variable, `*idle-timeout*`, 120000 ms,
  read when the notification is made.
- **Feed.** An event `idle` with `idle` (true or false), `since` and `lasted`;
  the snapshot has `idle` with the first two. `since` of an idle spell is the
  last input: the notice less the timeout. So the timeout only delays the news,
  and the figures stay true. `lasted` on the return is how long the user was away.
- **Reuse.** `next-linger` with a margin of 0 keeps `since` and `lasted`. No
  second mechanism for times.
- **Actor.** The return is the user's (`note-actor`); going idle is the system's.
- **Tests.** Pure: the stamp with its back-dated instant, both events, the
  snapshot, the encoding. One river test, with a short timeout and the virtual
  pointer: idle is published and input ends it. It also shows the bind works.
- `docs/control-socket.md` gains the event and the snapshot field.

## The user's decisions, 2026-12-26

1. Two minutes, provided scrolling counts as input ("two minutes without input
   seems likely only if i'm watching a movie .. or wandered off"). It counts:
   river resets the timer for every key, pointer, scroll, gesture, touch and
   tablet event (`Seat.queueEvent` and the tablet handlers, read in source).
2. Going idle does not end a linger, and a playing video counts as present:
   both proposed to the user, who answered with the condition above alone.

## Built 2026-12-26

- As sketched, with two differences. The fact carries its own `since`, so
  `lasted` is the difference of two published facts and `next-linger` is not
  used. A changed `*idle-timeout*` makes a new notification at the next manage
  sequence, so it can be set in the init file or at the REPL.
- `reconcile-idle-notifications`, `record-idleness` (`src/wm/seat.lisp`); the
  two handlers (`src/river/river.lisp`); `idle-events` (`src/model/events.lisp`).
- Every live seat is watched; the feed reports the primary one.
- `docs/control-socket.md`: the event, the snapshot field, a section "Idle".
- Evidence: unit suite, a cold lint and the headless suite pass, as does the
  perturbation of `*idle-timeout*`. The headless test goes idle on a real river
  and ends it with pointer motion. Four deliberate faults were tried; one
  survived at first, because a test compared snapshots built apart, and is
  caught since the test was repaired. Scrolling was read in source, not tested.
- Tests and code were written together, not red first.

Not live until the user promotes and restarts orrery.

Neighbours: IDE-020 has river's one-shot notice of the next key press, a
finer signal of engagement; IDE-018 wants waking on any input.
