# IMP-005: Run orrery as the session window manager

Today orrery runs inside a developer's REPL against a nested river. To use it
daily it needs a start path from river's init (`river -c ...`), a way for
Emacs/SLY to attach to the running image, and recovery when the WM thread
stops in the debugger (river stalls meanwhile; ADR-002).

Gated on QUE-001 (embedded slynk and crash survival). Needs IMP-002: a WM
without key bindings is not usable as the session WM.

## Progress (2026-12-06, branch `session-wm`, no slice by the user's call)

QUE-001 answered. The IMP-008 prerequisite was removed (the user agreed):
starting the session does not need a state feed.

Built:
- `src/session/skipping.lisp`: the session debugger hook. It records an error
  that has a SKIP-EVENT restart in reach (condition, backtrace, time) in a
  bounded `*error-log*`, reports it on stderr, and skips the event. Any other
  error goes to the hook it replaced. `orrery:recent-errors` reads the log.
  The integration harness now installs this hook too; its own copy is gone.
- `src/session/main.lisp`: `orrery:main` installs the hook, starts orrery,
  prints `orrery: managing <display>`, loads `$XDG_CONFIG_HOME/orrery/init.lisp`
  (a failure in it is reported, not fatal), waits for the WM thread, then
  exits. The exit code is 0 when river finished with orrery.
- `scripts/session.lisp`: river's init command (`sbcl --script`).
- slynk is started from the user's init file (option A, the user's choice).
  The README recipe was checked against SLY 20261028: `asdf:load-asd` on
  SLY's `slynk.asd`, then `slynk:create-server`.

Evidence, from headless river 0.5.2:
- When orrery is killed after it connects, river keeps running and logs only
  `debug(wm): active river_window_manager_v1 destroyed`. Nothing at info level.
- A second orrery started by a `while true; ... sleep 1; done` init loop
  takes over. The README documents that loop.
- After river ends, no orrery process is left.

Tests: unit (`t/skipping.lisp`, `t/init-file.lisp`), including stack
exhaustion (RSK-003). One end-to-end test (`t/session-script.lisp`): river
runs the script, and the init file sees orrery running. A mutation check
showed it fails when the init file loads before `start`.

Open:
- REQ-003 AC3 ("river reports no window manager") is a river behaviour that
  river 0.5.2 does not show. The restart loop recovers the session instead.
  The criterion needs rewording; that is a spec change for the user.
- Not verified: attaching a real Emacs to a real session (VH: the human's
  live check). A watchdog for a hung WM thread is deferred.
