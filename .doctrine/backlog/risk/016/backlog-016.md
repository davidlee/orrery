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
