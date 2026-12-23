# IMP-082: scripts/session removes a stale control socket left by a crash

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

The user answered DEC-121's open offer on 2026-12-06: yes, the launcher should
remove a stale socket.

Today a crash leaves `$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.sock` behind.
orrery never removes a file it finds at the path (DEC-121 point 5, RV-047
F-1), so the next session runs without a socket until the file is removed by
hand. The start report names the file and the command that removes it.

The hazard that kept this out of SL-011 (design § The socket server): if
`scripts/session` runs a second time inside a live session, it would delete
the running orrery's socket. The fix has to tell a stale file from a live one,
for example by removing the file only when a connect is refused. orrery itself
rejected a connect probe because it cannot prove the file is dead against
another process of the same user. The launcher does not run once: the
init loop runs it at every start and restart, serially, so only a manual
launch can race a live orrery. DEC-426 accepts that residual. (Corrected at
SL-049 reconcile; this said "runs once at session start".)

## Relations

- Answers DEC-121's fourth-round offer; concerns REQ-020.

## Resolved by SL-049 (2026-12-23)

Fixed by SL-049; audited in RV-287, reconciled in REV-055.
