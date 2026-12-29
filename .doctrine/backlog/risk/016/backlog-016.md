# RSK-016: The ready line can be garbled by a concurrent write to the session log

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Risk

Since SL-049 (DEC-432), the line "orrery: managing <display>" is load-bearing:
the watcher in `~/.config/river/init` restarts noctalia on each one. The WM
thread writes it (`announce-managing`, `src/session/main.lisp`) to main's
`*error-output*`, at about the moment main's thread loads the init file. Other
threads (control socket reports, WM warnings, the saver) write the same stream.
SBCL's fd-streams take no lock, so two overlapping writes can interleave
characters. A garbled ready line is not matched (`'orrery: managing'*`), and
noctalia is not restarted for that start: its bar and wallpaper can be lost, as
in ISS-059.

The pattern is older than SL-049: every session-log line is written this way.
The slice made one line load-bearing.

## Possible controls

- Serialise session-log lines: one lock (or one writer thread) for every
  `orrery:` line written to `*error-output*`.
- Or write the ready line with a single `write` of a preformatted string, which
  narrows but does not close the window.

Raised by RV-287 F-11 (`doctrine review show RV-287 -f F-11`).

## Since SL-057 (2026-12-30, RV-320 F-1)

The packaged session's supervisor (`packaging/orrery_session.py`) reads the same line
through a pipe that only orrery writes. It takes a garbled one for a start that never
became ready. The ready hook does not run, and after 30 s orrery is stopped and started
again. Windows survive. Three such starts in a row end the session.
`orrery: startup-complete` is read the same way: garbled, a later `quit` counts as a
failure and restarts after 1 s.

Measured with the same FORMAT calls on SBCL 2.6.9, the overlap forced on every trial:
about 2 of 1000 ready lines garbled by a main thread that prints 20 warnings, and none
of 1000 by one that prints a single line. In a real start the two need not overlap.

A control that closes the window: write each of the two lines, with a newline before and
after it, in one `write` system call to the descriptor. A pipe keeps a write of up to
PIPE_BUF (4096 bytes) whole.
