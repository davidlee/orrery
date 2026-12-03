# Key bindings via river-xkb-bindings-v1

## Context

orrery has no key bindings; everything runs from the REPL. REQ-004 (PRD-001
FR-004) asks for key combinations (keysym plus modifiers) bound to WM actions
or arbitrary Lisp functions, per seat, changeable at runtime. river 0.5 offers
this through `river-xkb-bindings-v1`: a global whose `get_xkb_binding(seat,
keysym, modifiers)` creates a binding object, which the client `enable`s and
which then sends `pressed` / `released` events.

SL-001 made that protocol's bindings generate and load correctly (it
references `river_seat_v1` from window-management). This slice delivers
IMP-002.

Constraints: ADR-002, under which the WM thread owns all state and other
threads post closures and request a manage sequence. Binding changes are
window-management state, so they are applied inside a manage sequence. FR-001
requires live modification from the REPL without restart.

## Scope & Objectives

- **Keysym resolution.** Names such as `"Return"` or `"x"` resolve to keysyms
  through libxkbcommon by a few CFFI calls (`xkb_keysym_from_name`), not the
  cl-xkbcommon system (that needs a C toolchain). Modifier names map to the
  protocol's `river_seat_v1.modifiers` bitfield.
- **Binding table.** A Lisp-side table of bindings (keysym, modifiers →
  function), editable from the REPL. Editing it requests a manage sequence.
- **Reconciliation.** In the manage sequence, orrery compares the table with
  the live binding objects for each seat. It creates and enables new ones,
  and destroys removed or changed ones.
- **Per-seat.** Bindings apply to every seat river advertises. Seats that
  appear later get the table; a removed seat's binding objects are destroyed.
  This replaces the single `wm-seat` slot where needed.
- **Dispatch.** `pressed` calls the bound function on the WM thread, inside
  the existing error containment (a failing action is reported and skipped,
  not fatal).
- **Demonstrative actions.** A few bindings that show the path end to end,
  for example spawning a terminal (`spawn` exists) and focusing the next
  window. The exact set is decided at design.

## Non-Goals

- **The action catalogue.** REQ-004's third acceptance criterion ("every
  action listed in this spec is reachable from a key binding") is met as
  actions are added by later slices. This slice provides the mechanism, not
  the catalogue.
- `river_xkb_bindings_seat_v1` (modifier watching, eating unbound keys) and
  `river_xkb_binding_v1.set_layout_override`.
- Key chords and modes (sequences, submaps), key repeat handling beyond what
  `stop_repeat` requires to be safe.
- An init file (REQ-002), external control (REQ-020), and multiple outputs
  (IMP-004).
- ISS-002 (cold-cache generation order). orrery's load path is unaffected.

## Affected surface

- `src/` — new binding module(s); `river.lisp` (seat events, binding
  events); `wm.lisp` (manage sequence, seat state); `session.lisp` (bind the
  `river_xkb_bindings_v1` global); `package.lisp` (exports).
- `orrery.asd` — runtime dependency on
  `…protocol/stable/river-xkb-bindings-v1`; CFFI for libxkbcommon.
- `t/` — unit tests for keysym/modifier parsing and table reconciliation;
  integration test if key injection is possible.
- `flake.nix` — only if the integration test needs a key-injection tool.

## Risks, assumptions, open questions

- **Q1 (research first): can integration tests inject key presses?** The
  integration suite drives a headless river (`t/headless.lisp`). Bindings are
  only exercised end to end if a test can send keys to river, e.g. through
  a virtual-keyboard protocol and a tool such as `wtype`. It is unknown
  whether river 0.5.2 supports one, and whether headless river delivers it
  to bindings. If not, end-to-end verification falls back to a manual check,
  and REQ-004's first criterion is verified by hand.
- **Q2:** What a binding's identity is for reconciliation (keysym +
  modifiers, or a user-chosen name), and how a changed function on an
  unchanged key is handled (no protocol churn needed).
- **Q3:** Whether `pressed` should run the action immediately in the event
  handler or queue it into the next manage sequence. Window-management
  changes are only legal in a manage sequence (ADR-002), so an action that
  focuses or closes windows needs one.
- **Q4:** How seat lifecycle interacts with binding objects: river may send
  seat events before the bindings global is bound.
- Assumption: libxkbcommon is already loaded at runtime (`nativeLibs` in
  the flake), so CFFI can open it by soname.
- Risk: protocol errors from river (for example a binding requested for a
  removed seat) end the connection. Reconciliation must order destroys and
  creates carefully.

## Verification / closure intent

- Unit: keysym and modifier parsing, including unknown names (error naming
  the name); table reconciliation as a pure function (old live set + table
  → creates and destroys).
- Integration (if Q1 allows): a bound key, pressed in headless river, calls
  its function; rebinding from the REPL takes effect without restart;
  unbinding stops it.
- Otherwise, a recorded manual check in a nested river for the same three
  behaviours.
- `just test`, `just lint` (0 warnings), `just integration`.
- REQ-004 criteria 1 and 2 are evidenced. Criterion 3 is explicitly left to
  later slices.

## Summary

Key bindings through river's xkb-bindings protocol: libxkbcommon keysym
resolution, a live-editable binding table reconciled per seat in the manage
sequence, `pressed` dispatched to Lisp functions, and a few demonstrative
actions. The action catalogue and the seat-level xkb features are out of
scope.

## Follow-Ups

- Action catalogue (focus, close, move, layout switching) for REQ-004
  criterion 3.
- `river_xkb_bindings_seat_v1` features, if a need appears (e.g. modifier
  watching for a leader key).
