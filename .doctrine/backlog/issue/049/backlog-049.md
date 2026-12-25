# ISS-049: A flush onto river's full socket buffer is an error: a river stalled in mid-slide ends animation for the session

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`wl-display-flush` in `vendor/cl-wayland-client/protocol.lisp` signals on any negative answer. `wl_display_flush` also answers -1
with EAGAIN when the socket is full, which is no fault of the connection: the rest goes out with a later flush.

The ticker (SL-037 PHASE-03) asks for 60 manage sequences a second while a strip slides. When river stops reading in mid-slide, the
socket fills in about 5 s. The ticker's request then signals, so the ticker reports it, closes the motion handoff and ends, as the design
says for any condition in its loop. After river goes on, scrolls jump until orrery restarts. Meanwhile a request from another thread,
such as `post-to-manage`, signals too, after its item was posted.

Evidence: the race review of PHASE-03 (RV ledger of that phase) held a headless river with SIGSTOP; the handoff closed after 4.66 s. That
the errno is EAGAIN is inferred, not read. Nothing slides before SL-037 PHASE-04, and by default before PHASE-05.

Ways out: let the binding treat EAGAIN as success; or have the ticker skip a tick while its last request is unanswered.

Ruling (user, 2026-12-17): accepted for SL-037. Not seen in use; to be picked up if it comes up under normal use.

## Probed (2026-12-26)

libwayland-client 1.26.0 on a socket pair nobody reads, one 12-byte request and
one flush at a time: the 278th flush answered -1 with errno EAGAIN (about 4.6 s
at 60 a second, as the race review measured). 5000 requests later the display
had no error, and once the socket was drained a flush sent the rest: 60000 bytes
queued, 60000 received. So EAGAIN is confirmed as the errno, and treating it as
success loses nothing. The unsent requests wait in libwayland's buffer, which
grows.

## Fixed (2026-12-26)

The binding's `wl-display-flush` answers 0 for EAGAIN and still signals any other
failure (`t/flush.lisp`, through the real libwayland). The ticker still asks 60
times a second while river is stalled; the other way out, skipping ticks while a
request is unanswered, was left out as state for little gain.
