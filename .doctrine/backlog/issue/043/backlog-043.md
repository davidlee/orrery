# ISS-043: A SIGTERM while orrery is already stopping cuts the stop short

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by SL-033's PHASE-09 on 2026-12-16.

**Seen.** A session runs `scripts/session` under a headless river, with a subscriber on the control socket. River is ended while the machine is
busy (two busy loops for each core). In 4 of 10 runs, and 1 of 12 in another loop, the stream ended without `stopping`. In one run the socket file was also
still there 10 s later. On an idle machine: 0 of 12.

**Reproduced.** Two SIGTERMs to orrery, 0 to 6 ms apart, on an idle machine: no `stopping` in 24 of 30 runs. One SIGTERM: `stopping` in 24 of 24, under load
too.

**Inferred.** When river ends it sends SIGTERM to its init command's process group (`main.zig`), and its connection closes. `main` can then be in its cleanup,
because the WM thread has ended, when the signal arrives. The signal makes SBCL exit from inside the cleanup, and the rest of the saver's stop
and the socket's is skipped. The two-signal case shows that such a signal does this; that river's end under load is the same case is not shown directly.

**Effect.** Small: orrery is ending anyway, and a client reconnects whatever ended its stream. But a socket file can stay behind, and the saver's last write
can be lost. `main`'s cleanup is older than SL-033.

**Possible repair.** Ignore SIGTERM once `main`'s cleanup has begun; its waits have bounds. That changes `main`'s shutdown, so it was not done
in SL-033. `docs/control-socket.md` says that `stopping` can be missing when river ends.

## Resolved by SL-049 (2026-12-23)

Fixed by SL-049; audited in RV-287, reconciled in REV-055.
