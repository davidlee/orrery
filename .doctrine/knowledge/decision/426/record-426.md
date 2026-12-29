# DEC-426: The launcher removes the control socket file only when it is the user's socket and a non-blocking connect is refused

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

## Amendment 2026-12-30 (SL-057, RV-320 F-7)

The one caller of `remove-stale-control-socket` is now `run-session` (`src/session/main.lisp`), just before `main`. `scripts/session.lisp` and the saved executable both start through it. The rest stands: `start`, the REPL and the tests remove nothing.
