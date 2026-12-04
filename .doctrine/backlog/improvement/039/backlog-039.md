# IMP-039: Layer shell: bind river_layer_shell_v1 so launchers, bars and notifications can show

Observed (2026-12-05, nested river 0.5.2): `(orrery:spawn "vicinae toggle")`
→ river logs `info(wm): window manager did not bind river_layer_shell_v1,
closing layer surface`. river shows wlr-layer-shell surfaces only when the
WM binds `river_layer_shell_v1`. orrery binds only river_window_manager_v1
and river_xkb_bindings_v1 (src/session/session.lisp `connect`; orrery.asd
protocol systems). So vicinae, noctalia, and any notification daemon cannot
show.

Protocol (river-layer-shell-v1.xml, in river's share/river-protocols/stable):
- global `river_layer_shell_v1`: binding it alone enables layer shell.
- `get_output` → `river_layer_shell_output_v1`: event `non_exclusive_area`
  (area left after exclusive zones; REQ-019 / IMP-031), request
  `set_default` (default output for new layer surfaces).
- `get_seat` → `river_layer_shell_seat_v1`: events `focus_exclusive`,
  `focus_non_exclusive`, `focus_none` (a layer surface holds keyboard
  focus; orrery must not fight it, and should refocus its last window on
  `focus_none`).

Steps, smallest first:
1. Generate bindings for the protocol (add the system to orrery.asd) and
   bind the global in `connect` when advertised. Unblocks launchers.
2. Per-seat objects: respect layer-surface keyboard focus.
3. Per-output objects: lay out in `non_exclusive_area` (IMP-031, REQ-019).
