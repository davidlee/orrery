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

## Resolved (2026-12-30)

The control of the last paragraph above: `write-session-line` (`src/session/main.lisp`)
writes each of the two lines, a newline at each end, in one `write` to descriptor 2. Other
session-log lines still share the unlocked stream and can garble one another; no program acts
on those. A log usually has a blank line before each of the two. The supervisor's child ends
an exhausted session with 2, not a literal 1 (RV-320 F-2). SPEC-001 follows by REV-072.

- **Measured,** the ready line against 20 warnings, both threads released at one moment, 1000
  trials, whole lines: 14 before, 1000 after. (The 2 in 1000 garbled of SL-057's measurement
  understated it: that overlap was looser. In a real start the two still need not overlap.)
- **Tests:** t/init-file.lisp reads each write apart, over a SOCK_SEQPACKET pair. Gate,
  integration, perturb, and lint on a cold cache are green.
- **The Arch package** of eded06f0 (SHA-256 7e1936a0...20bb6; archive a522fcf9...cacbf):
  the image probes and the supervisor's faults pass in the container.
- **A login in the guest** of `scripts/arch-guest`, driven by the agent: 4 starts, each seen
  as managing and each running the ready hook, 3 of them clean restarts by Super+Ctrl+Shift+F12;
  nothing stopped at 30 s; `orrery exit-session` returned to the login screen, status 0.
