# Fullscreen and maximised: remembered per-window marks, shown while focused

## Context

REQ-015 (PRD-001 FR-015): a window can be made fullscreen by the user or at
the client's request, and exiting restores its previous placement. IMP-030
splits this into two modes:

- **maximised** — the window fills its cell's usable area. Bar, gaps and
  border stay.
- **fullscreen** — the window fills the whole output, edge to edge. river is
  told (`river_window_v1.fullscreen`) and renders only that window, without
  borders.

Nothing for either mode exists in `src/` today. The river protocol
(`river-window-management-v1.xml`) already carries what both modes need: the
`maximize_requested` / `unmaximize_requested` and `fullscreen_requested` /
`exit_fullscreen_requested` events, plus the `inform_maximized` /
`inform_unmaximized`, `inform_fullscreen` / `inform_not_fullscreen` and
`fullscreen` / `exit_fullscreen` requests.

## Scope & Objectives

- Per-occurrence **mode marks** (maximised, fullscreen) on the window's
  `child` (S-4). The mark changes no structure, so the window keeps its slot
  (ADR-004) and exiting restores its tiled placement.
- **Marks are remembered, display follows focus** (user, 2026-12-06): while
  a marked window is focused, it is shown in its mode. When focus leaves, it
  is shown at its normal tiled size and the mark stays. When focus returns,
  the mode returns.
- The plan derives the shown geometry from the marks (pure, tested as
  decisions).
- Client requests honoured both ways, and the client informed of its state.
- User commands to toggle each mode, with default bindings.

## Non-Goals

- Restoring a *floating* placement on exit. Floating is not built yet; that
  half of REQ-015's acceptance criterion falls to IMP-053.
- The `fullscreen_requested` output hint. The window stays on its current
  output.
- Off-screen/clipped placement states (IMP-052). This slice only needs the
  existing visible/hidden state, so the link is soft (user, 2026-12-06).

## Settled during scoping

- **S-1 — what "focused" means** (user, 2026-12-06): a marked window shows in
  its mode while it is its **cell's active window** (the most recently focused
  window in that cell's history), not only while it holds seat focus. A
  fullscreen window on output B stays fullscreen while the user works on
  output A. It reverts only when focus moves to another window in the same
  cell. The plan decides this purely from the cell's history.

- **S-2 — layout independence** (user, 2026-12-06): a mark means the same in
  every layout. Maximised = the cell's usable area; fullscreen = the whole
  output. The plan applies marks after the rules run; rules know nothing of
  marks. **Constraint:** keep rule-interpreted marks cheap to add later (e.g.
  a scrolling strip showing a full-width column). So the mark is applied at
  one seam — a single pure step after rule evaluation — that a later
  rule-level override can hook into with the uniform behaviour as default.

- **S-3 — focus out of a mode** (user, 2026-12-06; was OQ-1): directional
  focus navigates the **base layer** (rules only); render uses the **shown
  layer** (base with marks applied, S-2's seam). From a shown mark, focus
  moves to its base-layout neighbour; that neighbour becomes the cell's
  active window, so the mark stops showing (S-1). Moving back restores it.

- **S-4 — a mark is per occurrence** (user, 2026-12-06; was OQ-3, on
  RFC-001 grounds): the mark belongs to the window's membership in one cell
  (the `child` in that cell's tree, `src/model/tree.lisp`), not to the
  window. This follows RFC-001 recommendation 1: per-occurrence state lives on
  the `child`. A window fullscreened in one context stays tiled in its other
  contexts. Consequence: client requests and `inform_*` are per window, so the
  design must route a request to occurrence(s) and derive the per-window
  client state from what is shown.

- **S-5 — who a request reaches** (user, 2026-12-06):
  - user commands (enter and exit): the focused occurrence only;
  - client `fullscreen_requested` / `maximize_requested`: the occurrences in
    cells currently on screen;
  - client `exit_fullscreen_requested` / `unmaximize_requested`: every
    occurrence. The window itself is done with the mode.
  - Open for design: a client entry request while the window is on screen in
    no cell. Candidate: its home occurrence (the one it was adopted into).

- **S-6 — maximised covers a container's tab bar** (user, 2026-12-06; was
  research T-5): maximised means the cell's usable area, whatever container
  the window sits in. A wish for "near-full-screen but with chrome" is
  answered by smart gaps and borders (IDE-005, a style option, sibling
  item), not by maximised.

S-1..S-6 are recorded as DEC-135..DEC-140 in the design run.

- **S-7 — client request is window state; user mark is occurrence state**
  (user, 2026-12-06; DEC-141, supersedes DEC-139 = S-5's client half): the
  client's request lives on the window (DEC-100: what river reports about
  the client); the user's mark lives on the child. The shown mode is a pure
  function of both, while the window is its cell's active window. Client
  requests are no longer routed to occurrences, so S-5's open fallback is
  moot. How the two combine is open (design inq-17).

OQ-2 (layout dependence) is settled by S-2.

## Open questions (for design)
- **OQ-4 — fullscreen and the bar.** Fullscreen covers the bar. Does a mark
  that is shown suppress bar and chrome drawing on that output, or does
  river's `fullscreen` alone cover it? Evidence: river's `fullscreen` request
  hands position and size to the compositor, and "all
  river_shell_surface_v1 objects above the top fullscreen window … continue to
  be rendered" (`river-window-management-v1.xml:934`). So orrery's own chrome
  above the window must be lowered or hidden; whether a layer-shell bar shows
  is unverified.
- **OQ-5 — client state follows the shown state.** `inform_*`, and river's
  `fullscreen` / `exit_fullscreen`, should track what is shown, not the mark.
  Since river owns a fullscreen window's geometry, showing and hiding a mark
  must send `fullscreen` / `exit_fullscreen` as focus moves within a cell.

## Affected surface

- `src/model/plan.lisp` — `evaluate` and placements
- `src/model/direction.lisp`, `src/model/neighbour.lisp` — focus movement
- `src/wm/` — window state, cell, chrome, river event handling
- `src/river/river.lisp` — protocol bindings
- `src/commands/commands.lisp`, `src/session/keymaps.lisp` — commands, bindings
- `t/` — pure plan tests, command tests

## Verification intent

- Pure tests: the plan for a marked window, focused and unfocused, in each
  layout kind OQ-2 settles on.
- Protocol behaviour: client requests set and clear marks; `inform_*` sent.
- REQ-015's criterion for the tiled case: enter and exit restore the tiled
  placement.
- Default-perturbation run green (POL-002); zero warnings (POL-001).

## Summary

## Follow-Ups

- Floating restore → IMP-053.
