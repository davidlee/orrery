# Pointer: click to focus, super+drag resize and swap, button bindings in keymaps

## Context

orrery does nothing with the pointer today. Everything it needs is already in
`river-window-management-v1`, which orrery binds: `river_seat_v1` sends
`window_interaction`, `pointer_enter`, `op_delta` and `op_release`, and accepts
`get_pointer_binding`, `op_start_pointer` and `op_end`. river leaves focus and
drag behaviour to the WM.

The user chose (2026-12-06) to start pointer work with this feature set:

- click to focus (IMP-041);
- super+right-drag resizes a tiled window (IMP-054, re-deciding DEC-017);
- super+left-drag moves a tiled window by dropping it on another window to swap
  the two (the user's choice; no floating layer yet);
- buttons bound in the existing keymap syntax (e.g. `"s-<mouse-1>"`), so modes
  and one-shot keymaps cover them too (the user's choice).

CON-001 (every pointer action has a key binding) applies. Resize already has
`grow-*`/`shrink-*`. Swap needs a key command: IMP-028, a swap across containers.

## Scope & Objectives

1. **Click to focus.** Handle `river_seat_v1.window_interaction` in the thin
   adapter, then focus through the path key commands use, so focus history is
   recorded.
2. **Pointer bindings in keymaps.** A keymap key may be a button with
   modifiers. Binding reconciliation creates, enables and destroys
   `river_pointer_binding_v1` objects next to xkb bindings, from one decision
   (`binding-operations`). A press runs its target as a key press does.
3. **Drag session.** A pure model of one pointer operation per seat: it
   starts on a binding press (`op_start_pointer`), takes `op_delta`, and ends on
   `op_release` (`op_end`). It knows the tree it started on, so it notices when
   that tree has been replaced underneath it (IMP-054 "grab identity").
4. **Drag resize.** `op_delta` → `tree-move-edge` on the edge(s) nearest where
   the drag began, with delta as a fraction of the container's extent.
   DEC-017 is superseded or amended to match.
5. **Drag swap.** On release over another window, swap the two windows,
   across containers. The same edit backs a key command (IMP-028), with the
   last-focused window as the second window.
6. **Cursor theme.** Send `river_seat_v1.set_xcursor_theme` per seat from a
   Lisp variable (name and size), so the cursor river draws during a drag
   matches the user's theme (the user's choice, from umbriel's `input.toml`).

## Non-Goals

- Floating windows and moving them by pointer (IMP-053, REQ-016's floating
  half).
- Mod+wheel bindings: river's WM protocol has no axis bindings (IMP-064,
  deferred by the user). The button syntax should leave room for wheel names.
- Focus follows mouse (`pointer_enter`), `pointer_warp`, and touch ops.
- Client-requested moves and resizes (`pointer_move_requested`,
  `pointer_resize_requested`): they stay no-ops, unless design finds them
  trivial once the drag session exists.
- Input device config protocols (input-management, libinput-config,
  xkb-config): IDE-006, a separate and mostly mechanical slice.
- Client-redraw lockstep during resize (IMP-054's second wrinkle), unless live
  testing shows tearing that matters; then it becomes a follow-up.

## Affected surface

- `src/river/river.lisp`: adapters for the seat's pointer events and for
  `river_pointer_binding_v1`.
- `src/wm/bindings.lisp`, `src/wm/seat.lisp`: binding reconciliation across
  both binding kinds; seat drag state.
- `src/model/keys.lisp`, `src/model/keymap.lisp`: button keys.
- `src/model/resize.lisp`, `src/model/tree.lisp`: the drag → edge-move
  mapping, swap across containers.
- `src/commands/commands.lisp`, `src/session/keymaps.lisp`: swap command and
  default bindings.
- `t/`: model tests (pure), headless tests for the protocol path.

## Risks, assumptions, open questions

- **Settled (XML):** `op_delta` is the total motion since the op started, not
  per event. `op_start_pointer` and `op_end` may be sent only in a manage
  sequence; `op_release` does not end the op.
- **Open:** which edge a resize drag moves: the quadrant where the drag begins
  (most WMs do this), or always the bottom-right edge.
- **Open:** whether the pointer binding's `pressed` event arrives in a manage
  sequence (where `op_start_pointer` must be sent) or needs deferring to one.
- **Risk:** the vendored cl-wayland-client may need fixes for arguments it has
  not marshalled yet (see 3aee1b6).

## Verification

- Pure tests: button key parsing and printing, binding operations across both
  kinds, the drag session's state transitions, drag → `tree-move-edge` deltas,
  swap across containers.
- Headless tests: a pointer binding is created and enabled for a keymap
  button, and destroyed when its mode leaves.
- Live check (VH, a human check): click focuses, super+right-drag resizes,
  super+left-drag swaps.
- Lint at zero warnings (POL-001). Default-perturbation run green (POL-002).

## Summary

## Follow-Ups

- IDE-006 becomes a slice for the three input-config protocols.
