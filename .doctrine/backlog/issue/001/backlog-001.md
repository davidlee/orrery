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
