# ISS-039: After a session unlock, orrery does not send focus again, so no window may have the keyboard

## Done (2026-12-23)

`record-session-lock` (`src/river/river.lisp`) now calls `forget-sent-focus`
for every seat on an unlock, so the manage sequence that carries
`session_unlocked` sends each seat's focus again. Docstrings of both updated.

Tests: `an-unlock-sends-the-unchanged-focus-again` (`t/layer-shell.lisp`, new,
red before the fix). `t/restore.lisp`'s keyboard row "a lock and an unlock" had
pinned the known limit (`:sends-nothing t`); it now expects the send. Unit suite
green, lint 0 warnings. Not checked live: headless river cannot lock, so the
user's next real unlock is the first live check. SL-033's design still names
the gap as a known limit; it is historical and was left as is.

## Agreed repair (sketch agreed with the user 2026-12-23)

Checked against the code and river's source on 2026-12-23:

- river `handleUnlock` (`~/.local/src/river/river/LockManager.zig:176`) runs
  `seat.focus(.none)` for every seat, then `server.wm.dirtyWindowing()`. The
  manage sequence that follows carries `session_unlocked`
  (`WindowManager.zig:319`), so a fix in the handler is seen by that sequence's
  `send-focus`.
- orrery: `record-session-lock` (`src/river/river.lisp:35`) sets
  `wm-river-locked-p` and posts `wm-locked-p`; nothing touches the sent focus.
  `send-focus` (`src/wm/seat.lisp:630`) skips a focus equal to
  `seat-sent-focus`.

**Fix:** on unlock (`locked-p` nil), `forget-sent-focus`
(`src/wm/seat.lisp:667`) for every seat of the WM, directly in the handler as
`record-layer-focus` does for `focus_none` (`src/river/river.lisp:~347`).
Re-sending a focus river still holds from under the lock is harmless:
focus_window is idempotent. Update `forget-sent-focus`'s docstring, which names
only the layer-surface reason.

**Tests:** unit, in `t/layer-shell.lisp`'s style (`focus-sent`,
`with-layer-seat`, `send-river-event`; lock events via
`session-event-work`/`a-river-manager` in `t/fixtures/drags.lisp:246`): after
lock then unlock, the seat's unchanged window is sent again; without the unlock
it is not. No integration test: headless river cannot lock the session.

Related, not in scope: ISS-041 (no clear_focus for an empty context).

Read from the source on 2026-12-15, during the design review of SL-033.

**Confirmed live 2026-12-16** (user, SL-033's VH-1): after an unlock no window had
the keyboard. Not recorded: what brought it back, and what the stream's `focus`
line named at the unlock.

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

**Likely repair.** On `session_unlocked`, call `forget-sent-focus` for each live
seat, as `focus_none` does for a layer surface.

SL-033's `focus` event names orrery's focused window during that gap. The repair
would remove that known limit from its design.
