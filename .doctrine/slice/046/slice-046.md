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

- **Move:** a step along an axis onto a container takes its slot in every axis
  layout, not only in `accordion`. This answers ISS-060.
- **Join:** a second directional edit and its commands. It enters an open
  neighbouring container, stacks with a neighbouring window, or leaves.
- **One pipeline:** move and join share step, climb, root wrap and stop
  reasons, and one command path. That covers embeds, multi-window selections
  and refusals, where the prototype diverges from move (F2, F3, F4).
- **Column rule:** one place decides the rule of a container made beside a
  window. In a strip that is the column rule, for split, group and join alike.
- **Flattening (settled, IMP-162 D4):** join stacks across its container's
  axis; a stack that would sit inside a container of its own rule is merged
  into it.
- Records and spec agree with the code. The prototype and its bindings are
  retired from the config when this ships.

## Non-Goals

- Leaked strip weights (ISS-062), already fixed separately.
- A `run-v` rule.
- Directional focus, and tab stepping commands (IMP-032).
- `overlay` beyond what D2 below decides.
- Swapping single windows across containers (IMP-145).
- Drag and drop, except where it already uses a function changed here.

## Affected surface

- `src/model/direction.lisp`, `side.lisp`, `tree.lisp` (`insert-beside`,
  `group-children`), `builtin-rules.lisp` (traits)
- `src/commands/commands.lisp` (move, group, split), `keymaps.lisp`,
  `src/packages.lisp`
- `src/model/style.lisp`, if the column rule becomes a style key
- `t/direction.lisp` and the command, split and style tests
- `~/.config/orrery` (outside the repo): `join.lisp`, `init.lisp`,
  `bindings.lisp`

## Open questions for design

Leanings are proposals from the sketch or the trial, not rulings.

- **D1.** Does a plain move ever enter a container? The prototype still lets
  it in `master-stack`. [never] This would reverse part of DEC-392: a step
  along the tab bar onto a tab that holds a container enters it.
- **D2.** Does a plain move in an `overlay` walk child order, or leave? [leave]
- **D3.** What does join do towards a minimised neighbour? [pass it, as move
  does; the prototype stacks with it, F1]
- **D5.** Where does the column rule live and who resolves it? Tree edits do
  not see the style. Candidates: a style key `:strip-column-rule` that the
  root's `:column-rule` param overrides, or a rule-parameter default, which
  SL-039 (in design) is building. [command input; root param, then style]
- **D6.** Does orrery ship default join keys? [yes]
- **Q7.** Where in a column does a joining window land? Entry is after the
  recent window today; the alternative is beside a chosen neighbour. A window
  arriving from the side has no nearest member in a column.
- **Q8.** What size does it get: an equal share, half of the window it lands
  beside, or the column's average? Today it gets weight 1. ISS-062 explains
  the reported quarter height and is fixed, so recheck the need first.
- **Q9.** When stacking with a lone window, which goes on top? Today the side
  decides (`side-ordered`): joining left puts W on top, joining right puts it
  below. Keep that, or always one end, as niri does (the bottom)?

## Risks & Assumptions

- Changing plain move alters shipped behaviour in every layout. Existing move
  tests will flip; each flip should trace to a ruling.
- ISS-062 changed `group-children` on 2026-12-21; design reads the code after it.
- SL-039 may settle where rule defaults live. Agree D5 with it so there are
  not two mechanisms.
- Assumption: DEC-026's one-tab `tabbed` after a leave stays as it is.

## Verification / Closure Intent

- Pure `tree-move` and join tables cover every row of the agreed behaviour
  table, including minimised neighbours, tabs, master-stack, strips and
  flattening.
- Command tests cover only what those cannot: embeds, multi-window selections
  and refusals.
- Tests supply their own config, keys and column rule (STD-001).
- Lint and the full gate are green, including the perturbed run (POL-002).
- A new DEC covers move and join, and one the column rule. DEC-024, DEC-175
  and DEC-392 are amended or superseded as the rulings require, SPEC-002
  § Directional movement matches, and ISS-036, ISS-060 and IMP-162 are settled.
- The user confirms the shipped version matches the trial, with the prototype
  removed.

## Summary

## Follow-Ups
