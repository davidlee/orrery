# IDE-006: Keyboard and touchpad config: river-xkb-config-v1, river-libinput-config-v1, river-input-management-v1

Found 2026-12-05 by comparing river 0.5.2's protocol XML (share/river-protocols/stable) with the generated names orrery's src/ refers to. river 0.5.2 ships six protocols; orrery binds two
(window-management, xkb-bindings) and IMP-039 adds layer shell. Three remain:

- `river-xkb-config-v1`: keyboard keymap, layout and options.
- `river-libinput-config-v1`: touchpad tap, scroll, acceleration.
- `river-input-management-v1`: input devices and seats.

Open: does river expect the WM to bind these, or may any client (a separate
config tool, a startup script)? If any client may, orrery need not own them;
a small CLI from IMP-038's autostart list would do. If orrery owns them,
config could live in Lisp beside the keymaps (`set-keyboard-layout` etc.).

Read each protocol's top-level description before deciding.
