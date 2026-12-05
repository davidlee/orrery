# Container selection: select-parent and select-child, drawn as an outline

## Context

Fulfils IMP-047, promoted from IDE-004 (user, 2026-12-05). IMP-005 (orrery as
the session window manager) needs it: daily use needs every container
reachable by key.

Focus is always a window. Container-level commands (`set-rule`, `cycle-rule`)
act on the focused window's container. DEC-029 added `cycle-root-rule` for the
root and deferred the general answer, a per-seat selection, because undrawn
selection state is unusable. SL-005 has since built the drawing pipeline
(pictures, painter, decoration and shell surfaces; DEC-041, DEC-044), and
DEC-037's ring stack has a slot for further rings. That removes the reason to
defer.

i3 prior art: `focus parent` raises focus to the container; `focus child`
lowers it; container-level commands then act on the focused container.

## Scope & Objectives

1. **Selection state.** Each seat holds a selection that is the focused window
   by default, or one of its ancestor containers.
2. **Commands.** `select-parent` raises the selection one level, stopping at
   the root. `select-child` lowers it one level toward the focused window.
   Both get default key bindings.
3. **Container-level commands act on the selection.** `set-rule`,
   `cycle-rule` and any other command that targets a container use the
   selected container when the selection is above the window. DEC-020's
   target resolver is the one place this enters.
4. **Drawn.** The selected container is marked on screen by a selection
   outline (four strips inside its container entry's rect) while the selection
   is above the window. Only the primary seat's outline is drawn (DEC-081).
5. **Lifetime.** The selection voids on any focus change or any tree edit not
   made through it (DEC-069, DEC-083). Container-level commands acting on it
   keep it (DEC-073); window-level commands and focus moves void it (DEC-074).

## Non-Goals

- Extending the selection across neighbouring windows, and grouping it with
  `set-rule` (IDE-007).
- Window-level commands on a container selection (move, swap, close a whole
  container). The design should say what they do (act on the window, or
  reset the selection) but not add container-level variants.
- The swap cursor (IDE-002) and drawing the insertion hint (DEC-025). The
  design must keep room for both, as IDE-004 asked, but builds neither.
- Stable container ids (IMP-029): not needed (DEC-064).
- Moving the insertion hint onto the selection mechanism (IMP-048).
- i3-style directional focus between containers (IDE-008).

## Affected surface (coarse)

- `src/wm/seat.lisp` — per-seat selection state.
- `src/model/tree.lisp` — ancestor lookup; target resolution (DEC-020).
- `src/commands/commands.lisp` — the two commands; container-level commands
  read the selection.
- `src/model/selection.lisp` (new) — the seat selection's private
  representation and resolver (DEC-064).
- `src/model/chrome.lisp`, `src/wm/chrome.lisp`, `src/wm/wm.lisp`,
  `src/model/style.lisp` — the selection outline. The bindings live in
  `commands.lisp`, and the painter needs no new step (DEC-077), so
  `src/session/keymaps.lisp` and `src/wm/paint.lisp` do not change.
- `t/` — matching tests.

## Design decisions (SL-008 design inquiry, 2026-12-05)

- CPT-005: selection is a general mechanism (kinds × validity policy); DEC-067:
  SL-008 builds its shape with only the seat-selection kind.
- DEC-064: (window, levels) private to one resolver; IMP-029 not needed.
- DEC-069: valid while its window is focused and the cell's tree is the one it
  was taken in; otherwise void. DEC-083: also void on any focus change, so it
  never revives.
- DEC-073: container-level commands act on the selection's container and keep
  it. DEC-074: window-level commands and focus moves act as now and void it.
- DEC-077: selection outline — four input-transparent strips inside the
  container entry's rect, above windows and tab bars.
- DEC-079: terms. DEC-080: Super+i / Super+Shift+i. DEC-081: per seat,
  primary seat drawn.
- Deferred: QUE-007 (multi-window selection cardinality).

## Open questions (as scoped; answered above)

- **OQ-1 Representation.** `(window, levels up)` resolved through DEC-020, or
  a container id (needs IMP-029). The first needs no ids but must define what
  happens when an edit changes the window's depth.
- **OQ-2 Lifetime.** Which events reset the selection to the window.
- **OQ-3 Frame.** How the frame is drawn: a ring on a container frame in the
  plan (DEC-035 gives the plan container frames) or a separate surface; its
  style keys.
- **OQ-4 Command semantics.** Does acting on a selected container (e.g.
  `cycle-rule`) keep the selection or reset it? What do window-level commands
  do while a container is selected?
- **OQ-5 Multiple seats.** Each seat's selection is independent; do all seats'
  frames draw?

## Risks and assumptions

- **SL-007 overlap.** SL-007 (RV-022 refactor, planned) renames and splits
  code in the same files, moves the test fixtures and adds chrome key readers.
  SL-008 is implemented after SL-007 lands; its design's citations, fixture
  paths and names are refreshed before SL-008's plan (design § Code impact).
- Assumes DEC-035's container entries carry each container's rect, so the
  outline needs no new geometry.

## Verification intent

- Pure tests: selection raise/lower/clamp, target resolution through the
  selection, void rules.
- Headless WM tests: commands act on the selected container; the outline is
  drawn while selected and removed once the selection voids.
- Manual (VH): navigate a three-level tree by key and change an intermediate
  container's rule.

## Summary

## Follow-Ups

- IDE-007: selection extension and grouping.
- IMP-048: insertion hint as a selection kind.
- IDE-008: directional focus between containers at the selection's level.
- QUE-007: one selection with n members, or n selections.
