# Move and join: one movement rule in every layout, and a column rule for strips

## User Impact

Super+Shift+arrows moves a window past its neighbour, whatever the neighbour
is: a window or a whole column. A second command, join, is the way in: it puts
the window into the neighbouring container, stacks it with the neighbouring
window, or takes it out of its own container. The two behave the same in every
layout. In a scrolling strip, the containers that join and split make follow
one setting, the column rule.

## Context

Originates from IMP-162 (column stacking), trialled from 2026-12-21 as
`~/.config/orrery/join.lisp`. The user has chosen to promote it (2026-12-21).
IMP-162 holds the behaviour table, the rulings made during the trial, the
review of the prototype (F1 to F11) and a promotion sketch. The prototype and
the sketch are evidence; this slice's design decides.

- Today a move that meets a container enters it (DEC-024), except in an
  `accordion`, which swaps with it. That exception shipped without a ruling
  (ISS-036, ISS-060).
- SL-044 already promoted the tab-bar part (DEC-392).

## Scope & Objectives

- **Move:** a step onto a container takes its slot in every layout, not only in
  `accordion` (DEC-400). This answers ISS-060. In an overlay a move leaves on
  every side (DEC-401).
- **Join:** a second directional edit and its commands. It enters an open
  neighbouring container, stacks with a neighbouring window, or leaves.
- **One pipeline:** move and join share step, climb, root wrap and stop
  reasons, and one command path. That covers embeds, multi-window selections
  and refusals, where the prototype diverges from move (F2, F3, F4).
- **Column rule:** one place decides the rule of a container made beside a
  window. In a strip that is the column rule, for join, split, edge drops and a
  window that leaves an embed up or down. `group` keeps its own default.
- **Master-stack columns:** windows not involved in an edit keep their columns
  when a window joins, and when one leaves a container inside the master-stack,
  the master's or a side column's, by join or by plain move (DEC-413 detail 5).
  A window that leaves the master-stack altogether changes nothing there.
- **Flattening (settled, IMP-162 D4):** join stacks across its container's
  axis; a stack that would sit inside a container of its own rule is merged
  into it.
- Records and spec agree with the code. The prototype and its bindings are
  retired from the config when this ships.

## Non-Goals

- Leaked strip weights (ISS-062), already fixed separately.
- A `run-v` rule.
- Directional focus, and tab stepping commands (IMP-032).
- Joining into an embed (IMP-210).
- Swapping single windows across containers (IMP-145).
- Drag and drop, except where it already uses a function changed here.

## Affected surface

- `src/model/direction.lisp`, `tree.lisp` (`insert-beside`), `rule.lisp` and
  `builtin-rules.lisp` (traits), `selection.lisp`, `drop.lisp`,
  `restart-state.lisp`
- `src/commands/commands.lisp` (move, group, split), `keymaps.lisp`,
  `src/packages.lisp`
- `scripts/perturb-defaults.lisp`; `docs/keys.md`, `layout.md`, `session.md`
- the tests listed in the design's section on verification
- `~/.config/orrery` (outside the repo): `join.lisp`, `init.lisp`,
  `bindings.lisp`

## Settled in design inquiry

Ruled by the user, 2026-12-21. Each record holds the alternatives.

| Record | Ruling |
|---|---|
| DEC-400 | A plain move never enters a container; join is the way in |
| DEC-401 | A plain move leaves an overlay on every side |
| DEC-402 | Join passes a minimised neighbour, as move does |
| DEC-403 | A window joining a column from the side lands at the bottom |
| DEC-404 | The entry policy places joining windows only, not the master's swap |
| DEC-405 | A joining window enters at weight 1 |
| DEC-406 | In a new stack the joining window comes second |
| DEC-407 | Join stacks inside master-stack too; a pair with the master takes its place |
| DEC-408 | Multi-window selections and refusals work as for move |
| DEC-409 | Join into an embed is a follow-up (IMP-210) |
| DEC-410 | The column rule is a param of the strip, with one default |
| DEC-411 | Join, split and edge drops follow the column rule; `group` does not |
| DEC-412 | Default keys: Super+Shift+Alt+arrows and Super+Ctrl+arrows |
| DEC-413 | The whole behaviour table, with six details no other record rules on |

## Risks & Assumptions

- Changing plain move alters shipped behaviour in every layout. Existing move
  tests will flip; each flip should trace to a ruling.
- ISS-062 changed `group-children` on 2026-12-21; design reads the code after it.
- SL-039 will hold rule defaults, the column rule's among them (DEC-410).
  Whichever ships second moves it, so that there are not two mechanisms.
- Assumption: DEC-026's one-tab `tabbed` after a leave stays as it is.

## Verification / Closure Intent

- Pure `tree-move` and join tables cover every row of the agreed behaviour
  table, including minimised neighbours, tabs, master-stack, strips and
  flattening.
- Command tests cover only what those cannot: embeds, multi-window selections
  and refusals.
- Tests supply their own config, keys and column rule (STD-001).
- Lint and the full gate are green, including the perturbed run (POL-002).
- DEC-024, DEC-175 and DEC-392 are amended or superseded as DEC-400 to DEC-413
  require. SPEC-002, SPEC-004, SPEC-005, REQ-014 and REQ-035 match, and
  ISS-036, ISS-060 and IMP-162 are settled.
- The user confirms the shipped version does what DEC-413's table says, with the
  prototype removed. It differs from the trial where the rulings do.

## Summary

## Follow-Ups
