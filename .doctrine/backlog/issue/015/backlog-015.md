# ISS-015: Session-script tests leave control sockets in the user's real XDG_RUNTIME_DIR

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found at SL-011 PHASE-08 VH-1 (2026-12-06).

Evidence:
- 14 stale sockets `/run/user/1000/orrery-wayland-{2..15}.sock`: one created
  20:40, thirteen at 20:43, during the user's `just promote` (gate,
  integration, perturbation run). `socat` gets "Connection refused" on each.
- `t/session-script.lisp` runs the real `scripts/session` (so `main`, which
  starts the control socket) under a headless river. Neither the tests nor
  their fixture set ORRERY_SOCKET or XDG_RUNTIME_DIR, so the socket lands at
  the default `$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.sock`, in the user's
  real runtime directory.
- Those tests end river with `terminate-process` (one with `:urgent t`, and a
  SIGKILL fallback), so `main`'s unwind-protect may never run.

Inference (unconfirmed): the perturbation driver's parallel rows each ran the
session-script tests, giving one socket per headless display.

Why it matters: start refuses any existing path (SL-011 PHASE-06 control J
shows reclaiming it is wrong), so a stale socket at a display number a later
session uses (a nested river, say) leaves that orrery with no socket.

Fix sketch: the session-script fixture sets ORRERY_SOCKET (or
XDG_RUNTIME_DIR) to a fresh 0700 directory per test, and the test asserts the
socket is gone after a clean exit. The user's runtime dir then never sees a
test socket.
