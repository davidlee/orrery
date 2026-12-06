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

- Per-window **mode marks** (maximised, fullscreen), kept separate from the
  layout tree, so the window keeps its slot (ADR-004) and exiting restores its
  tiled placement.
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

## Open questions (for design)

- **OQ-1 — focus out of a mode.** Hidden siblings have no plan neighbours, so
  how does directional focus leave a marked window? Candidate: compute
  neighbours from the unmarked layout.
- **OQ-2 — layout dependence.** The user noted that the focus-follows display
  "might depend on the workspace / container layout". Examples: monocle or
  tabbed containers, where the active child already fills its area, and
  scrolling. Is the mark per window, per (window, cell), or per container?
- **OQ-3 — scope of a mark.** A window attaches to many cells (ADR-005).
  Does a mark set in one cell apply in the others?
- **OQ-4 — fullscreen and the bar.** Fullscreen covers the bar. Does a mark
  that is shown suppress bar and chrome drawing on that output, or does
  river's `fullscreen` alone cover it?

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
