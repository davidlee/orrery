# IMP-041: Click to focus: focus a window on river_seat_v1.window_interaction

Found 2026-12-05 by comparing river 0.5.2's protocol XML (share/river-protocols/stable) with the generated names orrery's src/ refers to. orrery has no handler for `river_seat_v1.window_interaction`, sent
when a window is interacted with beyond the pointer passing over it (button
press, touch, tablet tool). river leaves focus to the WM, so clicking a
window probably does not focus it (inferred, not yet observed).

Fix: handle the event in src/river/river.lisp (thin adapter) and focus the
window through the same path as keyboard focus commands, recording focus
history. `shell_surface_interaction` is the same event for orrery's own
shell surfaces.

Related: CON-001 (every pointer action also has a key binding), DEC-017.
