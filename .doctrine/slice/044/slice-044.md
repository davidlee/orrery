# Tab bar as tabbed's axis: move and entry along the bar

## User Impact

Inside tabs, Super+Shift+Left/Right moves the window along the tab bar and out
at its ends; Super+Shift+Up/Down takes it out of the tabs, above or below,
instead of moving it one tab left or right. A window moved into a `tabbed`
container from the side lands at the near end of the bar, not after the tab
holding the recent focus.

## Context

Found by the user during the IMP-162 config trial (2026-12-21), and present
before it: `tabbed` has no axis, so it takes `default-step` and
`default-entry`. `default-step` walks tab order on every side (Up moves one tab
left). `default-entry` puts a newcomer from any side after the recent tab
(`*entry-policy* :after-recent`). The tab bar is drawn across, so the user
ruled that it counts as tabbed's axis for step and entry.

The prototype in `~/.config/orrery/join.lisp` (`tabbed-step`, `tabbed-entry`)
has been in use since then. This slice promotes that part alone. It does not
depend on the move/join trial (IMP-162 § Promotion sketch).

## Scope & Objectives

- `tabbed` gets a step handler: the default step along the bar (`:left`,
  `:right`); nil on `:top` and `:bottom`, so the climb and then the root wrap
  answer (DEC-175 as revised: a no-axis root wraps on every side).
- `tabbed` gets an entry handler: travelling `:left`, the last tab; `:right`,
  the first; `:top` and `:bottom`, `default-entry` (after the recent tab).
- A DEC records the ruling (DEC-392): the tab bar is tabbed's axis for step
  and entry, not for layout (`rule-axis` stays nil, so wrap and beside are
  unchanged). One constant, `+tab-bar-axis+`, states the bar's axis for these
  handlers and for `reach-step`.
- SPEC-002 § Directional movement states it, and § Rule traits and handlers'
  `tabbed` row names the handlers. DEC-039 is amended; ISS-036 and IMP-032 are
  annotated; ADR-004 §2 is unchanged (design § Records and follow-ups).
- Tests: pure `tree-move` tables. Existing rows that flip: `t/direction.lisp`
  "a rule with no axis steps by order" (`b :top` in `(tabbed a b c)`).

## Non-Goals

- `overlay`. It keeps walking order on every side; whether it should leave
  instead is IMP-162's D2. The test "overlay-moves-by-order-as-tabbed-does"
  is renamed, not changed.
- Move/join, the column rule and the `cross-rule` seam (IMP-162).
- Tab focus and reach behaviour (SL-041), which read the plan, not these
  handlers. `reach-step` may change only to read the shared bar-axis fact.
- Leaving a 2-tab container still leaves a 1-tab one (DEC-026).

## Summary

Two built-in handlers on `tabbed`'s traits, one DEC (DEC-392), SPEC-002 edits,
flipped and new direction tests. Once it lands, the config drops its copies.
Research (`research/research.md`) adds: one named fact for the tab bar's axis,
shared with `reach-step` (DEC-391), and the handlers as the default ones
evaluated along that axis.

## Follow-Ups

- Retire `tabbed-step`, `tabbed-entry` and their `set-rule-trait` line from
  `~/.config/orrery/join.lisp` (config is project-managed, user 2026-12-21).
- IMP-162 D2 (overlay).
