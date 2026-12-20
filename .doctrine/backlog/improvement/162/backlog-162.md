# IMP-162: Column stacking: a run's column can hold a stack of windows

RFC-006 priority 3, an option. `run-h` lays its children side by side; a
child may already be a container (IMP-101: "not designed for, not designed
out"), but there is no first-class notion that a column holds a stack.
Grouping, insertion and tab behaviour within a column are manual today.

## Open

- Is a stack a container rule inside the column (tabbed/overlay/share-v), or a
  run-level notion (run with a stack on the cross axis)?
- Interaction with the `:last` new-window policy used by strips and with
  DEC-025's insertion hint.
- How the stack presents inside a scrolling strip (tab bar or titles; see
  IMP-032 tab stepping).

## Config prototype (2026-12-21)

The user's direction: prototype in config, and trial "plain move swaps whole
columns" (the ISS-036 accordion rule, applied to `run-h`).
`~/.config/orrery/columns.lisp`, loaded from `init.lisp`; keys in
`bindings.lisp`. In a strip:

| key | W in a column | W alone, next to a column | W alone, next to a window |
|---|---|---|---|
| Super+Shift+Left/Right (move) | leaves it (unchanged) | swaps columns (**was: enters it**) | swaps |
| Super+Ctrl+Left/Right (`join-or-leave`) | leaves it, own column on SIDE | enters it (entry policy) | groups the two under the column rule |

Across the strip (Up/Down in `run-h`), `join-or-leave` is plain move: in a
future `run-v`, Up/Down would join and leave. The column rule is the root's
`:column-rule` param, else the config's `*column-rule*` (`share-v`). A split
across the strip (Super+s Down) makes a column of that rule, not `share-v`.

Leaving a `tabbed` column with two tabs leaves a one-tab `tabbed` (DEC-026's
opaque-rule lifecycle), not a lone window. The order when grouping with a lone
window follows `side-ordered` (from the right, W goes on top); joining an
existing column follows its entry policy. Niri appends at the bottom in both
cases.

**Gaps it marks (promotion candidates):**
- `side-rule` sees only the side. One seam, `(beside-rule container side)`,
  would serve split, group and the root wrap; the prototype redefines
  `insert-beside` to get it.
- Rule traits cannot be changed from config except by replacing the
  `run-h` entry (`rule-traits-with … :step 'accordion-step`).
- A root's params (`:column-rule`) cannot be set from config.

**Master-stack columns (user, 2026-12-21).** Plain move swaps past a
master-stack column. Joining one makes W the master from any side: the rule
`master-stack-entry` already applies from above and below, extended to every
side (`join-entry` in the prototype). Before this, a join made W the master
only from a side with no stack column and otherwise put it at the top of that
side's stack, so the result depended on `:left-max`. Plain move into a
master-stack outside a strip is unchanged.

**If kept:** a style key `:strip-column-rule` (named like `:strip-centre`),
which a root's `:column-rule` overrides through `run-params`. That also closes
the "root params cannot be set from config" gap. A second key,
`:strip-move :swap | :enter`, only if the trial makes the old dive wanted.

## Prototype, generalised (2026-12-21)

The user: "having one movement rule for when you're in a strip seems odd and
inconsistent". So the strip-only `columns.lisp` is replaced by `join.lisp`,
which applies one rule in every layout, and join moves to Super+Shift+Alt
("hold Super+Shift; Alt is the alternate move"). For W in parent P:

| | Super+Shift: move | Super+Shift+Alt: join |
|---|---|---|
| along P's axis, next to a window | swap | stack with it across P's axis: the column rule in a strip, else the cross share rule |
| along P's axis, next to a container | **take its slot (swap)**; was: enter it | enter it; a master-stack takes W as master |
| at P's end, or across P's axis | climb out (as shipped) | leave: climb out, past P's step handler |
| P stacked (tabbed, overlay) | own step (as shipped) | leave |
| P master-stack | own step (as shipped) | own step, but an entered master-stack takes W as master |

Plain move no longer enters containers in `share-h`, `share-v` or `run-h`
(the prototype gives them `accordion-step`). This replaces ISS-036's
accordion-only rule and its "no other movement may change" constraint, for the
trial. Join from inside a `share-v` column along its axis stacks the pair in a
`share-h`: it follows from the rule, and the trial will show whether it is
wanted. The stacked-P row refines the first sketch, which had tabbed fall
through to its own step: tabs are not places, so join leaves.

**Tab entry (user, 2026-12-21).** Found by the user, and present before the
prototype: a window moved into a `tabbed` container from the right landed
after the tab holding the recent focus (`default-entry`, `*entry-policy*
:after-recent`; `tabbed` has no axis), not at the end of the bar. The prototype
gives `tabbed` an entry handler, `tabbed-entry`: travelling `:left` gives the
last tab, `:right` the first, as along an axis, because the tab bar is drawn
across; from above or below it stays after the recent tab. Under the prototype
only join enters a tab container; plain move swaps past it.

**Join inside tabs (user, 2026-12-21).** Leaving on every side was
"counter-intuitive": join entered a tab container, then the next press threw
the window out. Now the tab bar counts as the container's axis, as it already
does for entry: join `:left`/`:right` walks the window along the bar (tabbed's
own step) and leaves at its ends. `:top`/`:bottom` leave. `overlay` has no bar
and leaves on every side.

Keys: Super+Ctrl+arrows are synonyms for Super+Shift+Alt+arrows (user).

**If adopted:** a DEC for the move/join rule (it supersedes ISS-036's
accordion-only scope), and one for tab entry and tab walking.

**Plain move inside tabs (user, 2026-12-21).** Super+Shift+Up inside tabs
moved the window one tab left: tabbed's step (`default-step`, no axis) walks
tab order in every direction. The prototype gives `tabbed` a step,
`tabbed-step`, that walks only along the bar (`:left`, `:right`). Up and down
answer nil, so the climb takes over. Move and join inside tabs are now the same
rule, and join's tab special case is gone. In a `tabbed` *root*, move up or down
falls through to the root wrap (DEC-175 as revised: a no-axis root wraps on every
side), so it takes the window out above or below the tabs.

**Join leaves a root as move does (user, 2026-12-21).** Join did not leave a
`tabbed` root at the ends of its bar: its leave stopped at the climb, and its
fallback to `tree-move` passed `:wrap nil`. Now leave falls back to the root
wrap (`wrap-root`), and join no longer passes `:wrap nil`, so where nothing above
has a place, join wraps the root exactly where move does (DEC-175 as revised).
For example, `(tabbed a b c)`, a joins left, gives `(share-h a (tabbed b c))`. A
strip still refuses, and so does a wrap along an axis root's own axis.
