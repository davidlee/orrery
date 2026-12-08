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
- buttons bound in the existing keymap syntax (e.g. `"Super+MouseLeft"`,
  DEC-113), so modes and one-shot keymaps cover them too (the user's choice).

CON-001 (every pointer action has a key binding) applies. Resize already has
`grow-*`/`shrink-*`. Swap needs a key command: IMP-028, a swap across containers.

## Scope & Objectives

1. **Click to focus.** Handle `river_seat_v1.window_interaction` in the thin
   adapter, then focus through the path key commands use, so focus history is
   recorded; a click always sends focus, and a window outside the current
   cell changes nothing (DEC-115). Click and focus keys share `take-focus`,
   so a focus key also takes the keyboard back from a layer surface
   (DEC-129, resolving ISS-007). A click during a pending switch discards it
   first (DEC-132).
2. **Pointer bindings in keymaps.** A keymap key may be a button with
   modifiers. Binding reconciliation creates, enables and destroys
   `river_pointer_binding_v1` objects next to xkb bindings, from one decision
   (`binding-operations`). A press runs its target as a key press does. A
   button is its own type beside `key` (DEC-113); only object creation
   dispatches on type (DEC-114).
3. **Drag session (DEC-120).** A per-seat drag slot. Bindable commands
   `drag-resize` and `drag-under-pointer` start it in manage, at the seat's pointer
   position (a new seat slot fed by `pointer_position`), and send
   `op_start_pointer`. Each `op_delta` recomputes the edit from the start tree.
   If the cell's tree is no longer the one the drag last wrote, the drag ends
   (`op_end`): IMP-054's "grab identity". `op_release` finishes and sends
   `op_end`. Seat removal discards the drag. Only a button binding's press
   starts a drag (DEC-126). `drag-live-p` ends a drag whose cell is no longer
   current, whose tree was replaced, whose window closed, or whose WM area
   changed (DEC-127), whose style changed (DEC-131), or while the session is
   locked; no drag starts while locked (DEC-130). It runs in a manage step and
   before each edit. The grab requires the rendered plan to be current: a plan
   records its tree, style and area (`plan-current-p`), and the drag takes its
   start style and area from it (DEC-133). A grab active when the session
   locks lasts until unlock, a river limitation (DEC-134, ISS-012). An ended
   drag leaves its slot `:ending` until the next manage sequence, and an
   `op_delta` for a seat with no drag also sets it: no start is sent while
   river may still hold a grab, so a start never replaces a pending `op_end`.
4. **Drag resize (DEC-123).** The start point's cell in a grid of the
   window's thirds picks the edges: a corner picks two, a side one, the centre
   the nearest. A picked edge no container has falls back to the opposite edge.
   `op_delta` → `tree-move-edge`, pixels divided by the owning container's
   extent, read from the start plan. Rendered live (DEC-122). DEC-017 is
   amended to match.
5. **Drag swap (DEC-124, DEC-122).** A new `tree-swap-items`: each item (a
   window or a container) takes the other's place and weight, across
   containers; `tree-swap` is
   unchanged (DEC-024). During the drag, outlines in two hardcoded colours
   mark the grabbed window and the drop target. One plan hit test serves the
   marker and the drop: a visible tile of the stored plan as rendered
   (DEC-128; the focused window, then plan order, breaks ties). Dropping on no window, a gap, the grabbed window or
   another cell does nothing. The key twin `swap-last` swaps the focused
   window with the seat's previous window (IMP-028).
6. **Cursor theme.** Send `river_seat_v1.set_xcursor_theme` per seat from a
   Lisp variable (name and size), so the cursor river draws during a drag
   matches the user's theme (the user's choice, from umbriel's `input.toml`).
   `spawn` exports `XCURSOR_THEME`/`XCURSOR_SIZE` when it is set (DEC-116).
7. **Default bindings (DEC-125).** Root keymap: `Super+MouseLeft` drag-under-pointer,
   `Super+MouseRight` drag-resize, `Super+Shift+Tab` swap-last (provisional,
   to be tried live). DEC-011 is amended.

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
- A cursor shape during drags (`wp_cursor_shape`): IMP-066.
- Swapping with a marked window (IDE-002); drops across cells or outputs.
- Ending a pointer grab during a session lock: river defers WM requests while
  locked (ISS-012, upstream).
- Client-redraw lockstep during resize (IMP-054's second wrinkle), unless live
  testing shows tearing that matters; then it becomes a follow-up.

## Affected surface

- `src/river/river.lisp`: adapters for the seat's pointer events, the session
  lock events and `river_pointer_binding_v1`.
- `src/wm/bindings.lisp`, `src/wm/seat.lisp`, `src/wm/mode.lisp`: binding
  reconciliation across both binding kinds, `*press*`, seat drag state,
  `take-focus` and click focus.
- `src/wm/wm.lisp`, `src/wm/drag.lisp` (new): the lock flag, the rendered
  cell, the drag session's manage steps, the cursor-theme step.
- `src/model/keys.lisp`: button designators.
- `src/model/plan.lisp`, `src/model/drag.lisp` (new), `src/model/tree.lisp`,
  `src/model/chrome.lisp`: plan area and currency, the hit test, the drag value
  and its edits, swap across containers, the swap outlines.
- `src/commands/commands.lisp`, `src/session/session.lisp`: drag and swap
  commands, default bindings, the cursor theme and `spawn`'s environment.
- `scripts/perturb-defaults.lisp`: the `cursor-theme` row.
- `t/`: model tests (pure), headless tests for the protocol path, a
  virtual-pointer fixture.

## Risks, assumptions, open questions

- **Settled (XML):** `op_delta` is the total motion since the op started, not
  per event. `op_start_pointer` and `op_end` may be sent only in a manage
  sequence; `op_release` does not end the op.
- **Settled (DEC-123):** which edges a resize drag moves.
- **Settled (DEC-120):** the pressed binding's work posts to the mailbox, which
  drains at the start of manage (wm.lisp:203), so `op_start_pointer` is legal.
- **Assumption:** river sends `pointer_position` before the pressed binding's
  manage sequence, so the drag start point is known. Check in a headless test.
- **Risk:** the vendored cl-wayland-client may need fixes for arguments it has
  not marshalled yet (see 3aee1b6).

## Verification

- Pure tests: button key parsing and printing, binding operations across both
  kinds, the drag session's state transitions, the edge grid and fallback,
  drag → `tree-move-edge` deltas, the plan hit test, swap across containers,
  the swap outlines in desired chrome.
- Headless tests: a pointer binding is created and enabled for a keymap
  button, and destroyed when its mode leaves. A real pointer gesture (press,
  motion, release) checks the target, the final `op_delta` and `op_end`.
- Live check (VH, a human check): click focuses, super+right-drag resizes,
  super+left-drag swaps with both outlines shown, `Super+Shift+Tab` swaps with
  the last window.
- Lint at zero warnings (POL-001). Default-perturbation run green (POL-002), with a new row for
  `*cursor-theme*`; the root-keymap row covers the button bindings.

## Summary

## Follow-Ups

- IDE-006 becomes a slice for the three input-config protocols.
