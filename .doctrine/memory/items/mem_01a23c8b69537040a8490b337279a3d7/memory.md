river's `stop` makes every seat inert (river `XkbBindings.zig:57`). A
`get_xkb_binding` sent after it creates no object on river's side, so the
next `enable` on that proxy is the protocol error "invalid object N", which
kills the connection (ISS-005).

orrery's rule: `stop` runs `end-session` on the WM thread inside a manage
sequence. `end-session` sends `stop` once and sets `wm-stopping-p`; `manage`
then skips reconcile, arrange and focus for the rest of that sequence.

Also: the river handlers read `*wm*`, so only the WM thread's last step (or
a `stop` that joined it) may clear `*wm*`. Clearing it on the WM thread mid-
dispatch gives NO-APPLICABLE-METHOD on NIL in the next handler.

Unverified: river events already in flight when `stop` goes out.
