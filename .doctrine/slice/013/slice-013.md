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
- Client fullscreen requests honoured both ways (maximise requests only
  under a config variable, DEC-150), and the client informed of its state.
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
  the `child`. A window the user fullscreens in one context stays tiled in its
  other contexts. A client's request is window state (S-7) and shows in every
  context whose marks do not override it. Consequence: client requests and `inform_*` are per window, so the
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

## Design outcome

The design run (`doctrine design tree SL-013`) settled every question:

| decision | settles |
|---|---|
| DEC-135..DEC-138, DEC-140 | S-1..S-4, S-6 |
| DEC-141 (supersedes DEC-139) | S-7: client request on the window, user mark on the occurrence |
| DEC-142 | request and mark combine by latest act; marks are unset, a mode or off (per dimension since DEC-157) |
| DEC-143 | typed mark slot; one copying constructor (IMP-069's prerequisite) |
| DEC-144 | a mark stays with its occurrence through moves and move-to-context |
| DEC-145, DEC-147 | rule plan → `show-zoom` → shown plan (`plan-zoom`); client state sent on transitions |
| DEC-146 | OQ-4: river covers a top-layer bar; container chrome hidden; fullscreen rings dropped |
| DEC-148 | `toggle-fullscreen` (Super+f), `toggle-maximized` (Super+m); code follows protocol spelling |
| DEC-149 | governance follow-through at reconcile |
| DEC-150 | client fullscreen honoured; client maximise ignored unless `*client-maximize*`; the request is two flags |
| DEC-151 | one informed mode; a transition leaves the old mode, then enters the new |
| DEC-152 | a window in no shown plan keeps its informed mode |
| DEC-153 | move-to-context onto an existing occurrence keeps the destination's mark |
| DEC-154 | code names say zoom, not mode: `show-zoom`, `plan-zoom`, `informed-zoom` |
| DEC-155 | the shown zoom follows the switcher's preview |
| DEC-156 | adoption sends the capabilities orrery honours |
| DEC-157 | user marks have two dimensions, fullscreen and maximised, each overriding the client's flag for its dimension; a client request clears only its own dimension's marks (RV-055 F-1) |

## Affected surface

- `src/model/tree.lisp` — the mark slot, the copying constructor, `tree-group`
- `src/model/plan.lisp` — `evaluate` and placements
- `src/model/rule.lisp` — rule evaluation feeding the plan
- `src/wm/` — window state, cell, chrome, river event handling
- `src/river/river.lisp` — the four client request events
- `src/model/resize.lisp` — `child-plus-weight` (copying constructor)
- `src/model/chrome.lisp` — rings for the fullscreen window
- `scripts/perturb-defaults.lisp`
- `src/commands/commands.lisp` — commands, bindings
- `orrery.asd` — system definition
- `t/` — pure plan tests, command tests; `t/fixtures/*.lisp` — shared fixtures

Read but not edited (reconcile, RV-065 F-2): `src/model/direction.lisp`,
`src/model/neighbour.lisp` (focus movement reads the rule plan),
`src/session/keymaps.lisp` (bindings live in `src/commands/commands.lisp`).

## Verification intent

- Pure tests: the shown plan for a marked window, active and not, for each
  mode; marks are layout-independent (S-2), so one layout suffices.
- Protocol behaviour: client requests set the window's request and clear the
  user's marks; client state sent on transitions only.
- REQ-015's criterion for the tiled case: enter and exit restore the tiled
  placement.
- Default-perturbation run green (POL-002); zero warnings (POL-001).

## Summary

## Follow-Ups

- Floating restore → IMP-053.
- Child metadata → IMP-069 (this slice lands the copying constructor).
- Smart gaps and borders → IDE-005 (sibling, after this slice).
- Overlay-layer bar under fullscreen → IDE-019.
