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

## Agreed sketch (2026-12-05)

Scope: steps 1 and 2. Step 3 (`non_exclusive_area`, `set_default`) stays
with IMP-031 / REQ-019.

1. Bind the global when advertised (optional: absent → NIL, no error).
   `wm-layer-shell` slot; released in `run` with the other globals.
2. One `river_layer_shell_seat_v1` per seat, made and reaped with the
   bindings-seat. `send-focus` sends only when a seat's focus differs from
   what it last sent; `focus_none` clears the last-sent focus so the next
   manage refocuses orrery's window. `focus_exclusive` /
   `focus_non_exclusive` need no action.

Why step 2 ships with step 1: `send-focus` sent `focus_window` every manage
sequence, and per the protocol a WM focus in the same manage sequence as
`focus_non_exclusive` denies the layer surface focus — on-demand launchers
would map but never get the keyboard.

Assumption: river does not move window focus by itself, so last-sent stays
true between sends.

## Implementation notes (2026-12-05)

- `bind-global` takes `:if-absent` (`:error` default, or NIL);
  `connect` binds `river_layer_shell_v1` with `:if-absent nil`, stored in
  `wm-layer-shell`, released in `run` (destructor sends `destroy`).
- `seat` gains `layer-seat` and `sent-focus`. `reconcile-layer-seats` runs
  in `manage` after `reconcile-xkb-seats`; `reap-removed-seats` destroys
  the layer-shell seat before the seat proxy.
- `send-focus` sends only on change; `focus_none` handler
  (`src/river/river.lisp`) calls `forget-sent-focus`.
- Tests: `t/layer-shell.lisp` (8 unit tests, red on the missing slot
  first); integration `layer-shell-is-bound-and-released`
  (t/shutdown.lisp) and the quiet-after-stop allowlist now include
  `river_layer_shell_v1.destroy`. Unit 3249/3249, integration 415/415,
  lint 0 warnings.
- Manual e2e (headless river 0.5.2, fuzzel): with the change river logs no
  "closing layer surface"; control with the bind suppressed logs
  `did not bind river_layer_shell_v1, closing layer surface`. The fuzzel
  process stays alive in both, so the river log is the discriminator.
- Seen: river logs `window manager did not set default layer surface
  output, choosing arbitrary output` — `set_default`, step 3 (IMP-031).
- Not verified here: vicinae in nested river (user's setup); a launcher
  with on-demand keyboard focus actually receiving keys.
