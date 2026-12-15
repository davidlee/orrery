# ISS-039: After a session unlock, orrery does not send focus again, so no window may have the keyboard

Read from the source on 2026-12-15, during the design review of SL-033. Not yet
tried in a live session.

**What river does.** An unlock clears every seat's keyboard focus (`handleUnlock`
in river's `LockManager.zig`: `seat.focus(.none)`). River then gives the keyboard
to a window only when the window manager asks.

**What orrery does.** `session_unlocked` only clears `wm-locked-p`
(`src/river/river.lisp`). `send-focus` (`src/wm/seat.lisp`) sends a window only
when it differs from the last one sent. An unlock does not change that, so nothing
is sent.

**Expected effect.** After an unlock no window has the keyboard until orrery next
sends a focus: a focus change, a click, or a layer surface closing. If focus did
change under the lock, river kept the request and acts on it at the unlock.

**Check first.** Lock, unlock and type, without clicking. If the keyboard works,
find out what sent the focus.

**Likely repair.** On `session_unlocked`, call `forget-sent-focus` for each live
seat, as `focus_none` does for a layer surface.

SL-033's `focus` event names orrery's focused window during that gap. The repair
would remove that known limit from its design.
