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
- **Keymaps.** Keymaps map a key (resolved keysym + modifier bits) to a
  target: a named command or a named keymap (DEC-003, DEC-004). They are WM
  state, edited from the REPL through `call-in-wm` (DEC-006). Keys are
  written `"Super+Shift+q"` (DEC-012); invalid keys are reported in the
  caller (DEC-013). Only the root keymap is ever active; modes are IMP-006
  (DEC-005).
- **Reconciliation.** One step in every manage sequence compares each
  seat's active keymap with its live binding objects, as a pure plan, and
  applies it (DEC-006).
- **Per-seat.** orrery tracks every seat; a removed seat is reconciled to no
  bindings and reaped (DEC-007). Each seat holds an MRU focus history; new
  windows focus on the primary seat (DEC-008). Replaces `wm-seat` and
  `wm-focus`.
- **Dispatch.** `pressed` posts the target to the mailbox; it runs in the
  following manage sequence with `*seat*` bound, and mailbox work runs
  contained: a failure is reported and skipped (DEC-009). `released` and
  `stop_repeat` are left to the generated defaults (DEC-010).
- **Demonstrative actions.** Super+Return spawn-terminal, Super+Tab
  focus-previous (MRU), Super+Shift+Q close-window (DEC-011).
- **Layering.** Split `src/` into one package per ADR-003 layer plus an
  `orrery` facade, and extend `scripts/lint.lisp` with the layer check
  (DEC-014).
- **Test quality.** Form a view on shared test helpers and fixtures, and
  act on it in refactor steps; leftovers to the backlog (DEC-016).

## Non-Goals

- **The action catalogue.** REQ-004's third acceptance criterion ("every
  action listed in this spec is reachable from a key binding") is met as
  actions are added by later slices. This slice provides the mechanism, not
  the catalogue.
- `river_xkb_bindings_seat_v1` (modifier watching, eating unbound keys) and
  `river_xkb_binding_v1.set_layout_override`.
- Key chords and modes (sequences, submaps; IMP-006), key repeat, and
  WM-drawn overlays (IDE-001).
- Fixing ISS-003; SL-002 avoids it (DEC-015).
- An init file (REQ-002), external control (REQ-020), and multiple outputs
  (IMP-004).
- ISS-002 (cold-cache generation order). orrery's load path is unaffected.

## Affected surface

- `src/` — every file (layer packages, ADR-003); new binding, keys, keymap,
  reconcile, focus-history, xkb and commands files.
- `orrery.asd` — runtime dependency on
  `…protocol/stable/river-xkb-bindings-v1`; CFFI for libxkbcommon.
- `scripts/layers.lisp` (new), `scripts/lint.lisp` — layer check.
- `t/` — unit and integration tests (DEC-016); helper refactor.
- `flake.nix` — add `wtype`.
- `.doctrine/project-orientation.md`, `README.md` — layer structure and
  REPL reload guidance (DEC-015).

## Risks, assumptions, open questions

Q1–Q4 are settled: research (Q1), DEC-009 (Q3), DEC-003/DEC-004 (Q2),
DEC-007 (Q4). The text below is kept as raised.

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

Per DEC-016: L1 unit tests; headless integration with `wtype` covering
REQ-004 criteria 1–2 and REQ-001 criterion 2; one recorded manual check in a
nested river with a physical keyboard; `just test`, `just lint` (0 warnings,
POL-001, incl. the layer check), `just integration`. REQ-004 criterion 3 is
left to later slices.

## Summary

Key bindings through river's xkb-bindings protocol: libxkbcommon keysym
resolution, a live-editable binding table reconciled per seat in the manage
sequence, `pressed` dispatched to Lisp functions, and a few demonstrative
actions. The action catalogue and the seat-level xkb features are out of
scope.

## Follow-Ups

- Command-definition form (a `defcommand` table: docstrings, listing, one
  command set for keys, REPL and a future socket; REQ-020, QUE-002): decide
  at the start of the action-catalogue slice, before the catalogue is
  written. Input: docs/GLIVER-VS-ARGEN.md §8.

- Action catalogue (focus, close, move, layout switching) for REQ-004
  criterion 3.
- `river_xkb_bindings_seat_v1` features, if a need appears (e.g. modifier
  watching for a leader key).
