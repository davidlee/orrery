Decided in SL-002 design (inq-seats, option A; user assent 2026-12-03).

- A seat record per river seat: proxy, active keymap (root; DEC-005), live map key to binding proxy, removed-p. wm-seats holds them in arrival order.
- seat event: append a record with the root keymap; the next manage's reconcile creates and enables its bindings.
- removed event: the handler only sets removed-p and clears the active keymap. The next manage (removal is always followed by manage_start) reconciles the seat against an empty keymap, destroying every binding, then a reap step destroys the seat proxy and drops the record (mirrors reap-closed-windows).
- Evidence: river_xkb_binding_v1.destroy has no manage-sequence restriction (river-xkb-bindings-v1.xml:102-107); after river_seat_v1.removed only destroy is honoured (SL-002 research).

Rejected: destroy in the removed handler (B) - a second binding-destroy path and protocol work in a handler; drop without destroy (C) - leaks protocol objects and proxy-table entries until disconnect.