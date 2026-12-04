river_xkb_bindings_seat_v1 (river 0.5.2; verified in source, SL-006 research):

- `ensure_next_key_eaten` arms ONE flag: the next non-modifier press and its
  release. It takes effect only at `manage_finish` (buffered in `requested`,
  applied in `manageFinish`, XkbBindingsSeat.zig:88-127). Last ensure/cancel
  in a sequence wins.
- Any bound press disarms it too (KeyboardGroup.zig:311-314). A mode that
  eats must re-arm in every manage sequence.
- `ate_unbound_key` has no payload; several eaten keys collapse to one event.
- The flag lives on river's seat, not on the bindings-seat object:
  `destroy` / inert resets only buffered requests (XkbBindingsSeat.zig:74-77),
  so the flag stays armed and silently eats the next key.
- `stop` makes every seat inert BEFORE finishing the manage sequence
  (WindowManager.zig:137-170, handleDestroy then manageFinish), so a cancel
  sent in the stop sequence is dropped. Cancel in an earlier, finished
  sequence (SL-006 DEC-062).
- `modifiers_watch` applies on receipt (not at manage_finish); there is no
  initial modifier snapshot, only changes; `modifiers_update` is sent before
  binding `pressed` in the same sequence.
- A second `get_seat` on a live seat is `object_already_created` (fatal).
