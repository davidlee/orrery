# IMP-061: Session start path starts slynk when river configures a port (QUE-001 part 1)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Why

QUE-001 (answered) part (1): when a slynk port is configured, the session
start path starts slynk; how the port is configured was deferred. Until now
slynk started at the end of the user's init file, so on 2026-12-06 a lockup
during the init file (ISS-003) left no REPL to inspect it.

## Done (2026-12-06, agreed with the user)

- River's init exports `ORRERY_SLYNK_PORT`; `main` calls `start-slynk` first,
  before `start` and the init file. It loads slynk from
  `$XDG_DATA_HOME/sly/slynk/slynk.asd` (SLY's own copy) and binds localhost.
- `slynk-port` (pure): unset/empty → NIL; otherwise a TCP port or an error.
- A failure (bad port, missing slynk, EADDRINUSE) is reported on stderr and
  the session goes on: an error on the main thread before `start` would
  otherwise end the process, and river's restart loop would crash-loop with
  no WM. `call-reporting-failure` is now shared with `load-init-file`.
- RSK-003 (session debugger hook) is unaffected: the WM thread binds its hook,
  with `end-wm-thread` as fallback, and slynk only sets the global hook when
  Emacs connects. Accepted residual unchanged: threads without their own
  binding (main, REPL) get slynk's debugger once Emacs connects.

Tests: `t/slynk.lisp` (unit). A real slynk start is not tested (no slynk in
the test environment; pure-tests-skinny-e2e).

## Rollout

The running session uses `.worktrees/stable`; slynk-from-river takes effect
once stable moves past this change. The user's init file keeps its
`(unless (find-package "SLYNK") …)` block until then — a no-op once orrery
has started slynk — and can drop it afterwards.
