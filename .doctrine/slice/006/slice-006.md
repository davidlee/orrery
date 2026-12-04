# Modal and prefix keymaps

## Context

SL-002 shipped keymaps as data. A binding's target is a named command or a
named keymap (SL-002 DEC-004). Each seat has an active keymap, and one step in
every manage sequence reconciles that seat's river binding objects against it
(SL-002 DEC-006). The active keymap is always the root: pressing a key bound
to a keymap only warns "modes are not supported yet"
(`src/wm/bindings.lisp:53`), and DISABLE in the binding plan is unused.

This slice delivers IMP-006: a seat can switch to another keymap, and leaves it
by a rule the keymap declares. Constraints: ADR-002 (the WM thread owns all
state, so a mode switch is WM state applied in a manage sequence) and ADR-003
(pure decisions below, thin protocol appliers above).

## Scope & Objectives

- **Switching.** Pressing a key bound to a keymap makes that keymap the
  seat's active keymap. The existing reconcile step then enables its bindings
  and disables the rest.
- **Exit rules**, a property of the keymap:
  - *one-shot* (prefix key): back to root after one command;
  - *sticky*: stay until cancelled;
  - *on modifier release*: stay while given modifiers are held (e.g. Super).
  - A cancel key (e.g. Escape) leaves any non-root keymap.
- **Eating unbound keys.** While a non-root keymap is active, keys it does not
  bind do not reach the focused window. This uses
  `river_xkb_bindings_seat_v1` (`ensure_next_key_eaten`, `ate_unbound_key`).
  A one-shot keymap also exits on an unbound key.
- **Modifier-release exit** through `river_xkb_bindings_seat_v1`'s
  `modifiers_watch` and `modifiers_update` (since v3). `released` on a
  binding cannot detect it (river-xkb-bindings-v1.xml:169-171).
- **Passthrough mode** (user, 2026-12-04). A built-in binding, Super+Escape,
  toggles a raw passthrough mode: every other key reaches the focused window,
  and only the same binding exits it.
- **Per-seat state.** Each seat's mode is held per seat. A seat that is
  removed leaves no mode state or seat-level protocol objects behind.
- **Live editing** keeps working: redefining the active keymap from the REPL
  takes effect in the next manage sequence (REQ-004 criterion 2).

## Non-Goals

- WM-side key repeat (river does not repeat bindings; needs a timer thread).
- Drawn overlays: a switcher carousel or key-help popup (IDE-001).
- Chords or timeouts on prefix keys.
- Keymap targets carrying arguments (IMP-019).
- `river_xkb_binding_v1.set_layout_override`.

## Affected surface

- `src/model/keymap.lisp` — exit-rule property on keymaps.
- `src/model/` — new pure mode-transition decisions (press, unbound key,
  modifiers update, cancel → next active keymap).
- `src/model/reconcile.lisp` — binding plan starts using DISABLE.
- `src/wm/bindings.lisp`, `src/wm/seat.lisp`, `src/wm/wm.lisp` — dispatch of
  keymap targets; per-seat mode; seat-level bindings object lifecycle.
- `src/river/river.lisp` — handlers for `ate_unbound_key`, `modifiers_update`.
- `src/session/keymaps.lisp` — keymap definition carries the exit rule.
- `src/commands/commands.lisp` — Super+Tab placeholder, if the switcher is in
  scope (Q1).
- `t/` — unit tests for the transitions; headless tests via `wtype`.

## Open questions

- **Q1 (boundary): is the Super+Tab MRU switcher in this slice?** IMP-006's
  worked example: hold Super, Tab steps back through the seat's MRU history
  (DEC-008), Shift+Tab steps forward, Escape cancels, releasing Super commits.
  It needs switcher state per seat (history snapshot + position) on top of the
  mode mechanism. It is the main user of modifier-release exit.
- **Q2 (research):** `river_xkb_bindings_seat_v1` lifecycle: when to call
  `get_seat`, the `object_already_created` error on a second call, and
  destruction on seat removal.
- **Q3 (research):** whether headless river with `wtype` can test modifier
  release and key eating (does `wtype` release modifiers as separate events?).
- **Q4:** whether `ensure_next_key_eaten` must be re-armed after every key
  while a mode is active. gliver failed to re-arm in nested keymaps.
- Risk: a bug that leaves a seat stuck in a key-eating mode makes the keyboard
  unusable. The cancel key and seat removal must always restore root.
  Research found a second path to it: river sends no modifier snapshot, so a
  Super released before `modifiers_watch` lands is never reported
  (research.md X2).
- Prior art: gliver (`~/.local/src/gliver`), surveyed in SL-002
  `research/raw/gliver-survey.md`.

## Verification / closure intent

L1 unit tests for every mode transition (pure). Headless integration with
`wtype` for switching, one-shot exit, cancel, and unbound-key eating, and for
modifier-release exit if Q3 allows; otherwise a recorded manual check in a
nested river. `just test`, `just lint` (0 warnings, POL-001, layer check),
`just integration`.

## Summary

## Follow-Ups
