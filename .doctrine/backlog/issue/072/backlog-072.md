# ISS-072: quit does nothing when river withholds manage sequences

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found in SL-049's design (inq-2, DEC-423), 2026-12-23.

`quit` (`src/commands/commands.lisp:306`) only posts `end-session` to the
mailbox. The post runs in the next manage sequence. When river withholds
manage sequences (ISS-020's trigger), `orrery quit` from a terminal changes
nothing and reports nothing, though the command's docstring calls it the way
back from a broken session.

SL-049 gives `orrery:stop` a last resort (DEC-422): a stop flag, a
`wl_display.sync` wakeup, and the WM thread sends river's `stop`. `quit` could
use the same escalation once SL-049 lands. Kept out of SL-049 because its
scope names `stop`, a SIGTERM and river's end, not `quit`.

## Joined SL-049, 2026-12-23

The user agreed to fix this in SL-049 (DEC-429): `quit` becomes a command
performed on the caller's thread, so the control socket runs it without the
mailbox; it starts the stop's stopper thread, which escalates by DEC-422's last
resort. A river test runs `orrery quit` while sequences are withheld.

## Back to the backlog, 2026-12-23

The proportion review undid DEC-429 (superseded by DEC-431, user agreed):
the trigger was seen once, and SIGTERM to orrery already runs `main`'s cleanup
and the launcher's restart. SL-049's last resort is a process exit under
`main` (DEC-430), started only by a waiting caller of `stop`. If this is taken
up later, DEC-429 records the design: a command-table attribute for commands
performed on the caller's thread, with `quit` first.
