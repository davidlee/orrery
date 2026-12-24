# Input reaches the right window: focus, presses and the switcher after a transition

## User Impact

After a context switch, a hidden pad, a closed float or a window switch, typing
and pointer presses go to the window the screen suggests:

- Typing never goes to a window that is no longer shown.
- A seat always has a keyboard window when its context shows an open one.
- A press acts on what is under the pointer, not on a tile hidden beneath it.
- The window switcher steps only onto windows it can show, and other focus
  commands treat a running switch in one consistent way.

## Context

Theme B of RFC-009 (the v1 programme): eight defects where the keyboard or a
press ends up on no window, or on the wrong one, after a transition.

Each was probed on 2026-12-24 against `main` at 30ad5cae, with throwaway unit
probes over the test fixtures. "Observed" below is a probe's result. The probes
are in `.doctrine/state/slice/054/probes/` (gitignored). None was tried in a
live session.

| item | observed | cause (read in the code) |
|---|---|---|
| ISS-041 | click the focused window, then switch to an empty context in one sequence: no `clear_focus`, then or later. Without the click, one is sent | `forget-sent-focus` stores NIL, which also means "river was asked for no window" |
| ISS-051 | a seat that focused only a pad's window has no keyboard window once the pad hides, though the context shows three. One seat is enough | `keyboard-focus` reads only the seat's own history |
| ISS-050 | a swap press in the sequence where a maximised float closes does nothing; over an ordinary float it grabs the tile beneath | `drag-start-site` reads zooms from the stored plan, which still holds the closed window's |
| ISS-056 | a swap press on a folded strip in a float, or on a minimised floating container's bar, grabs the tile beneath. A plain press on the same strip is right | `hit-tile` hits window frames, and the strip belongs to a container |
| ISS-055 | a second seat's Super+arrow onto a folded strip follows the first seat's history (76 of 240 random setups). See below for one seat | the plan's active window comes from the primary seat; the press rule uses the seat's own history |
| IMP-172 | stepping the switcher onto a window whose tier was hidden previews nothing; the next step goes on | `step-switch` does not check that a candidate is shown |
| IMP-174 | `pin` with the pins hidden moves the switch to the next window; with them shown it stays. `toggle-floating` ends the commanding seat's switch either way | `forget-occurrences` drops the window before the tier is shown |
| IMP-090 | `focus-next`, `focus-last`, `focus-other-layer` and directional focus leave a pending switch up, so the keyboard does not move; `focus-sibling` ends it | the first four call `take-focus`, the last `end-gesture` first |

Two reports were out of date:

- **ISS-055:** with one seat, press and key differed in 15 of 240 random setups.
  In the five inspected, a pad covered every open window of the group: the press
  then takes the keyboard to the pad, and the key stays put.
- **IMP-174:** its table says `toggle-floating` keeps the switch when the floats
  are shown. It now ends it.

Bound by: SPEC-006 (input), SPEC-003 (contexts and display), DEC-058 (a pending
switch is committed by release and discarded by any other exit), DEC-129
(user-requested focus always sends), DEC-132 (a click discards a pending switch),
DEC-250 (a direction onto a strip does what a press on it does), DEC-264 (the
switcher spans the drawn tiers), DEC-263 and DEC-284 (departures), DEC-328 (ordinary
focus skips minimised windows), DEC-376 (what a bar press takes), QUE-009 (no drag under a zoom).

## Scope & Objectives

1. **What river is told** (ISS-041). "Send again" and "no window" become
   distinct values.
2. **Which window has the keyboard** (ISS-051). Ruled by the user on 2026-12-17:
   a seat with no history in the context takes the context's active window.
   With only floats open that is the topmost as drawn. `focus-other-layer` and
   `toggle-pinned-focus` share the rule, so they change with it (RV-305 F-3).
3. **What a press hits** (ISS-050, ISS-056). Closed windows' zooms do not block a
   press, and a container's bar in a float is not see-through.
4. **One rule for a folded strip** (ISS-055). Super+arrow uses the press rule within its
   layer (DEC-474), skipping minimised windows (DEC-328):
   `subject-window`, with the seat's own history; retire `strip-focus-window` if
   its other caller, in `src/model/selection.lisp`, allows.
5. **The pending switch** (IMP-090, IMP-172, IMP-174). One stated rule for what
   steps, tier changes and focus commands do to it.

Affected surface: `src/wm/seat.lisp`, `src/wm/mode.lisp`, `src/wm/drag.lisp`,
`src/wm/wm.lisp` (the fallback, before `arrange`), `src/model/plan.lisp`,
`src/model/display.lisp` (`plan-without`, `cell-window`), `src/model/tree.lisp`, `src/model/neighbour.lisp`,
`src/model/selection.lisp`, `src/commands/commands.lisp`,
`src/commands/tiers.lisp`, `src/wm/membership.lisp`, `src/model/drop.lisp`,
`src/model/drag.lisp`, `src/model/switch.lisp`, and their tests.

### Questions answered in design

- **OQ-1 (IMP-090), answered (DEC-463):** the focus commands end a pending switch
  first, then measure from the committed focus. They leave selection-mode up, unless
  the keyboard crosses to another cell, as today.
- **OQ-2 (IMP-174), answered (DEC-363):** a switch ends when `pin`, `unpin` or
  `move-window` takes its previewed window to another cell. `toggle-floating` ends
  it already.
- **OQ-3 (ISS-056), answered (DEC-470):** on a floating container's bar, a swap press
  takes the whole float; a resize press moves the edge of the float's outline nearest
  the pointer, or does nothing when the float is minimised.
- **OQ-4 (ISS-055), answered (DEC-474):** the key stays put. Super+arrow never
  enters a higher layer; the user selects the layer to do that.
- **OQ-5 (ISS-051), answered (DEC-472):** the fallback window is recorded in the
  seat's history, last. Filtering out windows held only briefly is IDE-020, not this
  slice.
- **OQ-6 (ISS-041), answered (DEC-478):** when the sent focus was forgotten and no window
  is wanted, `clear_focus` goes only while orrery believes a window has the keyboard, or
  river holds a request that gives it to one (amended after RV-305 F-1).
- **OQ-7 (IMP-172), answered (DEC-479):** a step passes over a window no shown cell can show.

### Risks and assumptions

- `t/layer-shell.lisp` holds a test of ISS-041's present behaviour, marked "as it
  is today, not as it should be". It changes with the fix.
- ISS-041's effect on the user, typing into a window out of sight, is inferred
  from river's source.
- A press as a *fullscreen* float closes still does nothing: no tile was on screen.
- `keyboard-focus` and `hit-tile` have many readers. A change there can reach
  drops, chrome colours and restore.

### Done when

- Each probe is a failing test first, then passes.
- `just gate`, `just integration` and `just perturb` are green (POL-002).
- One integration test shows ISS-041 against a real river, if river exposes the
  difference (STD-005).

## Non-Goals

- Rules of layout and group edits (RFC-009 theme D).
- The switcher's look, or new focus commands.
- Selecting a layer whose windows are all minimised or hidden: IMP-236.
- Presses on chrome by a second seat, which orrery drops today.
- RSK-005's remainder: a mode entered with its modifier already down.

## Summary

## Follow-Ups
