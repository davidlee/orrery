# IMP-091: Floating interaction: modifier-drag move and resize, dialogs and parented windows float by default

Criterion 2's pointer resize and the keyboard move/grow commands have
moved to IMP-111, which is the next step here; what stays is criterion
3, the initial placement and the dimension hints below.

Slice B of the floating split agreed on 2026-12-07. Slice A is SL-016, which
adds the floating model, plan entries and the toggle. This item covers what is
left of PRD-001 REQ-016:

- **Criterion 2:** modifier plus drag moves a floating window, and modifier
  plus secondary drag resizes it. Extend the drag lifecycle in
  `src/model/drag.lisp` (SL-012) with a floating-box target. Do not build a
  second drag path. Clamp the box to the usable area.
- **Criterion 3:** dialogs and windows with a parent float by default. River
  sends a `parent` event and a `dimensions_hint` event
  (river-window-management-v1).
- Initial placement: use the client's size hint, centred on the parent when
  there is one.
- Keyboard commands that move and resize a box. CON-001 requires them in the
  same slice as the pointer drag. Include `window-center` (the user's umbriel
  `Mod+Shift+C`, floating windows only).
- Whether a drag stores the clamped box (DEC-185).
- Whether a window shown floating is told it is not tiled (DEC-191 keeps
  every window tiled in SL-016). A dialog sized from `dimensions_hint` is the
  first case that wants a client-chosen size. Needs: a per-window state derived
  from the shown occurrence, a diffed operation pair like the zoom states, and
  a rule for rings and shadow when the client's size differs from the box.
- Move and grow keys on a float may edit its box (DEC-188 leaves them free).

Trigger: SL-016 closed.

## Relations

- After SL-016. References REQ-016, IMP-053, SL-012.
