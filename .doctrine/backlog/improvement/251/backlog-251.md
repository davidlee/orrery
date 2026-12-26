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

## Sketch (proposed, not agreed)

- Orrery binds the notifier with one timeout, a variable.
- An `idle` fact in the snapshot, with its `since`, and an event on a change:
  the same treatment as `locked`.

## Open

- Whether idleness ends a linger, as a lock does, or is reported beside it.
- The instant of the last input is the notice less the timeout; whether
  `since` is that instant.
- An inhibitor (a video playing) counts as not idle. Newer versions of the
  protocol can ignore inhibitors; which of the two is wanted.
- `docs/control-socket.md` gains the fields. Whether a spec governs them.

Neighbours: IDE-020 has river's one-shot notice of the next key press, a
finer signal of engagement; IDE-018 wants waking on any input.
