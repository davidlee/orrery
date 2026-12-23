# ISS-020: stop clears *wm* after a timed-out join, orphaning a still-running WM thread

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Observed live, 2026-12-07 ~10:30 (stable worktree, session under river
`wayland-4`).

## Symptom

orrery was unreachable from SLY and the control CLI: every call reported
`not-running`. Yet the WM thread (`orrery`) was alive in `wl_display_dispatch`,
with its gate open, `finished-p` NIL and `stopping` NIL. `*wm*` was NIL. Only a
SIGKILL ended the process. The init restart loop then started a fresh orrery.

## Cause (code, verified by reading)

`stop` (src/session/session.lisp, around :160-172):

```lisp
(handler-case (call-in-wm (lambda () (end-session wm)) :timeout timeout)
  ((or not-running no-answer) () nil))          ; no-answer swallowed
(unless (eq sb-thread:*current-thread* (wm-thread wm))
  (sb-thread:join-thread (wm-thread wm) :default nil :timeout timeout)
  (sb-ext:compare-and-swap (symbol-value '*wm*) wm nil))  ; cleared even if join timed out
```

When the WM thread does not take the call (`no-answer`), `end-session` never
runs and the join times out. `stop` still clears `*wm*`. The result is a WM
thread that still holds river's single window-manager binding, but that
nothing can reach. A further `start` cannot replace it either, because river
allows one WM.

## Trigger (inference, not verified)

River had stopped starting manage sequences: after `*wm*` was restored by hand,
`call-in-wm` still timed out with `no-answer`. The session log shows outputs
disconnecting and the seat repeatedly binding and releasing around 10:28.
Probably a screen lock or DPMS (display power-off). Why river withheld
manage_start is open. It may be a separate issue.

## Fix direction

- `stop` must not clear `*wm*` unless the WM thread has ended. On a timed-out
  join, signal or return a failure that says the WM is still running.
- Consider a last-resort path that needs no manage sequence: for example, a
  WM-thread-side check of a stop flag on every dispatch, or closing the display
  fd. Then `stop` works when river withholds manage sequences.
- Related teardown side effect: a SIGKILL leaves `$XDG_RUNTIME_DIR/orrery-<display>.sock`
  behind. The next orrery then starts without a control socket ("exists, and
  nothing was touched"). Consider removing the file when no process is
  listening on it (connect gets ECONNREFUSED).

Related: RSK-009 (the same timed-out join, seen from tests).

## Resolved by SL-049 (2026-12-23)

Fixed by SL-049; audited in RV-287, reconciled in REV-055.
