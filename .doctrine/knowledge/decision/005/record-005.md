Decided in SL-002 design (inq-modal-scope, option A; user assent 2026-12-03).

- Keymaps exist as recursive data per DEC-004.
- Reconciliation takes a seat's active keymap as a parameter; per-seat state holds an active keymap that is always the root in SL-002.
- Binding a key to a keymap target is accepted and stored; pressing it reports that modes are not supported yet and does nothing else.
- Modes (switching, one-shot/sticky exit, cancel, eating unbound keys via river_xkb_bindings_seat_v1) are IMP-006. Slice scope unchanged.

Rejected: one-shot prefixes without key eating (B) - unbound keys leak to the focused window, no cancel; full modes now (C) - brings river_xkb_bindings_seat_v1 into scope, roughly doubling the slice.


Note 2026-12-05 (SL-006 reconcile, DEC-060): always-root is replaced by
DEC-053. A keymap target makes its keymap the seat's mode, and reconcile
gives the seat exactly that keymap's binding objects. IMP-006 was delivered by
SL-006.
