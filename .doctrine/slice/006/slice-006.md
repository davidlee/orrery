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
  seat's active keymap. The existing reconcile step then creates its
  bindings and destroys the rest (DEC-052).
- **Exit rules**, a property of the keymap:
  - *one-shot* (prefix key): back to root after one command;
  - *sticky*: stay until cancelled;
  - *on modifier release*: stay while given modifiers are held (e.g. Super).
  - Cancel keys (default Escape and Ctrl+g) leave any non-root keymap that
    does not opt out (DEC-054).
- **Switcher.** Super+Tab steps through the seat's focus history while
  Super is held, previewing the candidate; release commits, a cancel key
  discards (DEC-058).
- **Clean stop.** Stopping orrery leaves no eat request armed in river
  (DEC-062). Exception: if the stop-time cancel itself fails, the stop
  still completes and river eats one key.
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

- `src/model/keymap.lisp` — mode options on keymaps (exit rule, cancel,
  eating) and cancel-key injection.
- `src/model/mode.lisp`, `src/model/switch.lisp` (new) — pure exit
  predicates, watch mask, eat requests; the pending switch.
- `src/wm/bindings.lisp`, `src/wm/seat.lisp`, `src/wm/wm.lisp`,
  `src/wm/mode.lisp` (new) — dispatch of keymap targets; per-seat mode;
  bindings-seat lifecycle; two-phase stop.
- `src/river/river.lisp` — handlers for `ate_unbound_key`, `modifiers_update`.
- `src/session/keymaps.lisp` — keymap definition carries the exit rule.
- `src/commands/commands.lisp` — switcher commands and keymap, passthrough
  keymap; root Super+Tab and Super+Escape.
- `t/` — unit tests for the transitions; headless tests via `wtype`.

## Settled questions

The design run settled the scoping questions (design.md; DEC-052..DEC-062):

- **Q1** The Super+Tab switcher is in scope (user); DEC-058, DEC-061.
- **Q2** One bindings-seat per seat, made in reconcile, destroyed in the
  seat reap (DEC-055).
- **Q3** wtype holds a modifier within one run; one run per gesture with an
  explicit release (DEC-059; ASM-001 confirms `modifiers_update`).
- **Q4** Eating is re-armed in every manage sequence and cancelled on
  leaving (DEC-056); stop is two-phase so no cancel is lost (DEC-062).
- Risk: a stuck key-eating mode is tracked as RSK-005, mitigated by
  injected cancel keys (DEC-054), the early modifier watch (DEC-055,
  DEC-061) and the two-phase stop (DEC-062).
- Prior art: gliver (`~/.local/src/gliver`), surveyed in SL-002
  `research/raw/gliver-survey.md`.

## Verification / closure intent

L1 unit tests for every mode transition (pure). Headless integration with
`wtype` for switching, one-shot exit, cancel, unbound-key eating, the
switcher, passthrough and stop while eating; a recorded manual check in a
nested river for switcher feel, the fast tap and stuck-mode recovery
(DEC-059). No test depends on the default config (IMP-036). Gates:
`just test`, `just lint` (0 warnings, POL-001, layer check),
`just integration`.

## Summary

## Follow-Ups
