# IMP-006: Modal and prefix keymaps

## Context

SL-002 ships keymaps as data (DEC-004: a binding's target is a named command
or a named keymap) and reconciles each seat's river bindings against that
seat's *active keymap*, which is always the root. Binding a key to a keymap
is accepted; pressing it reports that modes are not supported yet.

## What is missing

- Switching a seat's active keymap when a keymap target is pressed.
- Exit rules, as a keymap property: one-shot (prefix key, back to root after
  one command), sticky (stay until cancelled), or on modifier release; a
  cancel key.
- Eating unbound keys while a non-root keymap is active, so they do not reach
  the focused window: `river_xkb_bindings_seat_v1` (e.g.
  `ensure_next_key_eaten`). One-shot exit on an unbound key needs the same
  interface. SL-002 lists that interface as a non-goal.
- Modifier-release exit: `river_xkb_bindings_seat_v1.modifiers_watch` (since
  v3) and its `modifiers_update` event (followed by `manage_start`).
  `river_xkb_binding_v1.released` cannot detect it: releasing only the
  modifiers does not fire it (river-xkb-bindings-v1.xml:169-171).

## Worked example: Super+Tab MRU switcher

- Hold Super; the first Tab opens the switcher and moves to the previous
  window in the seat's MRU history (DEC-008); further Tabs advance;
  Shift+Tab goes back; Escape cancels; releasing Super commits and closes.
- Needs: a per-seat switcher state (history snapshot + position; history
  reordered only on commit), a transient keymap (Tab, Shift+Tab, Escape)
  exited on modifier release, `modifiers_watch` for Super.
- Presentation: live preview (focus and raise each candidate) needs nothing
  more; a drawn carousel is IDE-001.
- Holding Tab to auto-advance needs WM-side repeat (river does not repeat
  bindings): a timer thread posting work and sending `manage_dirty`
  (ADR-002), and `stop_repeat` handling. Optional.
- Candidate for SL-002 (inq-actions): Super+Tab toggles between the two most
  recent windows.

## Prior art: gliver (~/.local/src/gliver, Guile, StumpWM-style)

Survey: SL-002 research/raw/gliver-survey.md (pi, spot-checked).
- Mode switch enables the mode's bindings, disables the rest, arms
  `ensure_next_key_eaten` on all seats; `ate_unbound_key` aborts the prefix
  (gliver/core/keybinding.scm:213-283).
- Escape and C-g are injected as abort bindings into every non-passthrough
  keymap; a `persist` flag gives sticky modes (keybinding.scm:161-172,
  243-250).
- Reported gaps to avoid: nested keymaps do not re-arm key eating; a
  `*prefix-timeout*` is defined but unused. Its protocol XML predates
  `modifiers_watch`, so no prior art for modifier-release exit.

## Notes

- Origin: SL-002 design, inq-modal-scope (option A, 2026-12-03).
- Expect a research round on `river_xkb_bindings_seat_v1` (lifecycle, the
  `object_already_created` error for a second `get_seat`).
