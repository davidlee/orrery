# IMP-257: Expose River session identity in the subscription snapshot

Panopticon SPEC-003 identifies an Orrery window by (river_session, window_id).
A subscriber reconnect or Orrery restart can leave the same window alive.
River restarting or the session ending resets the identity boundary. The
snapshot's started and restored fields cannot identify that boundary.

## Proposed contract

Publish an opaque river_session string on every subscribe snapshot using
the startup identity Orrery uses for restart state. See session-identity
and restart-store in src/session/restart-state.lisp and the saved-session
comparison there. Use the captured value so replacing a socket path later
cannot relabel the running session. Return JSON null if unknown, including
an inherited WAYLAND_SOCKET where the named display is unreliable.
Document equality and unknown handling in docs/control-socket.md.

## Acceptance examples

- Two subscribers and an Orrery restart against the same River socket
  observe equal tokens. A surviving window keeps its restored ID.
- Replacing the River listener at the same path changes the token. See
  t/saver.lisp for the stable symlink example.
- Missing identity still permits a snapshot. Two unknowns prove no continuity.
- A matching token cannot establish focus during a capture gap. Feed replay
  is separate work (IMP-250, RFC-012 question 10).
