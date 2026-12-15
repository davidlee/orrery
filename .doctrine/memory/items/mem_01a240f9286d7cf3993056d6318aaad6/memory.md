River queues keyboard events per seat (`Seat.queueEvent`) and drains the
queue only while the WM is idle **and** no manage sequence is scheduled
(`while (!server.wm.scheduled.dirty)`, river 0.5.2 `Seat.zig:479-505`).

Events that schedule a manage sequence (`dirtyWindowing`):
- a press matching a binding (`XkbBinding.pressed`, `XkbBinding.zig:138-145`);
- a key eaten by `ensure_next_key_eaten` (`KeyboardGroup.zig:339-343`);
- a change of a watched modifier (`KeyboardGroup.zig:406-421`).

Consequences for orrery:
- A key typed after a mode key is processed only after that sequence's
  `manage_finish`: the mode's bindings exist and eating is armed. No key
  slips past a mode change (refutes SL-006 research X1).
- wtype steps in one run do not collapse into one manage sequence; no
  pauses between steps are needed for ordering.
- Unwatched modifier changes do NOT schedule a sequence, so they can share
  a sequence with a later press.

Verify against river source when upgrading past 0.5.2.

The same queue holds pointer motion, buttons and touch (read at river dba7e0e,
`Cursor.queueMotionRelative`, `queueButton`; `Seat.processEvents`). So:
- the `pointer_position` sent with a `shell_surface_interaction` is the mouse
  press's own position (CHR-036, DEC-234);
- a button release is processed only after the press's `manage_finish`, by when
  `op_start_pointer` has taken effect (RSK-012, a reading, not a delayed test).
