# RSK-015: The control socket runs commands while the session is locked

Split from RSK-007 on 2026-12-23. The user chose to leave the socket for later
when the key half of RSK-007 landed.

A request to orrery's control socket that arrives while the session is locked
runs as it would unlocked. The exposure is small: the peer is a process
already running as the user, and the socket is mode 0600. SL-011 chose to add
no code for it (option A of SL-011's `inq-lock`).

Mitigation: the socket reads the same lock state the key path reads
(`wm-river-locked-p`, through `live-keymap` in `src/wm/bindings.lisp`). It
refuses commands while locked. Open: whether queries and subscriptions still
answer (a bar reads state under a lock), and whether some commands are
allowed, as `:locked` binds are.
