# ISS-005: A stop racing a manage sequence that creates bindings is a protocol error

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Observed (merging ISS-001 onto SL-002 PHASE-04..06, 2026-12-03; reproduced)

ISS-001's `senders-refuse-after-river-finishes` (t/shutdown.lisp) sent
`river_window_manager_v1.stop` from a closure in the first manage sequence.
`manage` (src/wm/wm.lisp) runs the mailbox first, then `reconcile-bindings`
(src/wm/bindings.lisp), which created the default bindings after the stop:
`get_xkb_binding` (new id 5) then `enable` on 5. river answered
`wl_display#1: error 0: invalid object 5`; `wl-display-dispatch` signalled
in the WM thread, and the integration run aborted.

## Cause (river source, ~/.local/src/river)

- `WindowManager.zig` `.stop`: destroys the WM, sends `finished`, and makes
  every `river_seat_v1` inert.
- `XkbBindings.zig:57` `get_xkb_binding`: `args.seat.getUserData() orelse
  return` — on an inert seat it creates no resource for the new id. The
  client's next request on that id is then an invalid-object error.

## Exposure (inference)

Any `stop` river processes before a binding-creating `get_xkb_binding` +
`enable` pair:

- `stop` from another thread (session `stop`, through the ISS-001 gate) can
  land between the WM thread's own writes, which are not gated: the gate
  orders sends against teardown, not against the WM thread's protocol writes.
- Likely the same for any other new_id request on an object river made inert
  (e.g. `river_window_v1.get_node` in the `window` handler) — unverified.

The window is narrow (bindings are created on a new seat or a keymap
change), and the protocol error kills the connection that `stop` was ending
anyway. Cost: the WM thread exits through an unhandled error instead of
cleanly; in `--non-interactive` SBCL that quits the process.

## Mitigated in tests

`t/shutdown.lisp` tests that stop from inside a manage sequence first wait
for the seat, so the bindings exist before the stop.

## Fix sketch (options)

- Send `stop` on the WM thread (via the mailbox) and skip the rest of that
  manage sequence's protocol writes once stopped.
- Or treat a dispatch error after a stop was sent as a normal end in `run`.
- Upstream: river could create an inert binding resource instead of none
  (as `get_seat` would need too) — worth reporting.

Related: ISS-001 (gate), ISS-004 (session lifecycle).

## Resolution (2026-12-04)

Fixed in SL-002 PHASE-07 (f2f16100), found by audit RV-006; design.md updated at reconcile (6673d86b).
