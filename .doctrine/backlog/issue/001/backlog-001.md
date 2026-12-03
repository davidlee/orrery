# ISS-001: Session: shutdown race and timed-out call-in-wm closures

Found reviewing ADR-002 against `src/session.lisp`. Neither changes the
threading model; both are implementation bugs.

1. **Use after free on shutdown.** After `finished`, the WM thread's `run`
   destroys the manager proxy and disconnects the display. A `refresh` or
   `call-in-wm` from another thread in that window calls `manage_dirty` /
   `wl_display_flush` on freed foreign memory and can crash SBCL. Same if
   either is called before `start` or after `stop` (`*wm*` is NIL: a Lisp
   error, less severe). Fix: a running/stopping state guarded so that senders
   and teardown can't interleave; senders refuse cleanly when not running.
2. **Timed-out closures still run.** `call-in-wm` signals an error on timeout
   but leaves its closure in the mailbox; it runs on the next manage
   sequence, after the caller was told it failed. Fix: mark the request
   abandoned so the WM thread skips it.

Test against headless river (`t/headless.lisp`): refresh racing stop; a
call-in-wm that times out does not run later.

## Fix (2026-12-03, branch `iss-001-session-gate`, worktree `.worktrees/iss-001`)

Not yet merged. Both bugs reproduced red first: the race test crashed SBCL
with an unhandled memory fault; the timed-out closure ran a second later.

- `src/model/gate.lisp` (new, L1): a lock plus an open flag.
  `through-gate` runs a send while open; `close-gate` waits for anyone
  inside, then shuts it. The WM thread closes the WM's gate in `run`'s
  cleanup, before destroying the manager and disconnecting the display.
- `src/session/session.lisp`: every send from another thread goes through
  `send` (gate + flush). `refresh`, `call-in-wm`, `spawn` signal
  `not-running` when `*wm*` is NIL or the gate is closed. `stop` sends only
  through the gate, and always joins the WM thread.
- `call-in-wm`: each request is claimed by CAS, `:pending` → `:running`
  (WM thread) or `:abandoned` (caller). A caller that times out abandons
  it and gets `no-answer`; the closure never runs. If the WM stops while a
  caller waits, it gets `not-running` at once, not after its timeout.

Tests: `t/gate.lisp` (unit: open, closed, close waits for a sender);
`t/shutdown.lisp` (headless: refuse before start / after stop / after river
finishes; timed-out call never runs; pending call fails promptly on stop;
`refresh` racing `stop` ×10). `just test` 299/299, `just integration`
35/35, `just lint` 0 warnings.

Merge note: main's uncommitted SL-002 work adds an xkb-bindings destroy to
`run`'s cleanup; keep `close-gate` first in that cleanup.

Not fixed: the vendored `wl_display_flush` binding signals an error when
the socket buffer is full (EAGAIN), seen only under a busy `refresh` loop.

## Merged (2026-12-03)

Merged onto the working line after SL-002 PHASE-04..06 (`utlpkzkq`).
`run` cleanup: `close-gate` first, then the xkb-bindings, manager and
display. PHASE-04's REPL senders (`update-keymap`/`bind`/`unbind`) go
through `call-in-wm`, so they inherit the gate. The merge exposed ISS-005:
a `stop` before `reconcile-bindings` in the same manage sequence is a
river protocol error; the shutdown tests now wait for the seat first
(`start-settled`). After both merges: `just gate` 374/374 + lint 0,
`just integration` 106/106.
