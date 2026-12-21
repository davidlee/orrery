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

## Review of join.lisp (2026-12-21)

Code-review posture, no ledger. "Probe" = verified headlessly over
`tree-join`/`tree-move` (`.doctrine/state/imp-162/probe.lisp` style); "code" =
read, not run.

- F1 (high, probe): join groups W with a minimised neighbour:
  `(share-h a (:minimised b) d)`, a joins right → `(share-v (:minimised b) a)`.
  Move passes the bar. `join-along` tests `minimised-p` on the container branch
  only.
- F2 (med, code): inside an embed, join at the edge wraps the embed's tree;
  move passes `:wrap nil` and attaches beside the embed (`move-out-of-embed`).
- F3 (med, code): a run that joins out spreads (`edit-selected-item` →
  `unwrap-run`); a run that moves keeps its arrangement (`settle-run`).
- F4 (med): join returns no stop, so a strip's refusal is silent (probe:
  `(run-h a b)`, a joins down); move says `refuse-root-only`. Nothing refuses a
  root-only `*column-rule*` (code).
- F5 (low, code): `join-along` recomputes the neighbour instead of asking P's
  step handler; an axis rule with its own step would be bypassed.
- F6 (low): `enter-neighbour` is `take-step` with `:join t`; `join` repeats
  move's inputs assembly.
- F7 (low): `(not (eq rule 'tabbed))` stands in for "a stacked rule whose step
  answers along its bar".
- F8 (low): `strip-p` tests `root-only-p`, a proxy for run-h.
- F9 (low, code): `group` still uses `side-rule`; in a strip Group-down makes
  `share-v`, split-down the column rule.
- F10 (low, probe): `(share-v a (share-h b c))`, b joins right →
  `(share-v a (share-v c b))`: same-rule nesting (the untried "join along a
  column's own axis" case).
- F11 (nit): banner's master-stack row is garbled; its overlay MOVE cell hides
  that overlay's `default-step` walks order on every side (the defect fixed for
  tabbed).

## Promotion sketch (2026-12-21, proposal)

Move and join differ only where the step names a sibling S, so one pipeline
serves both, with a `:mode :move | :join` input read by `take-step`:

    step handler ─names S─► take-step: move → swap/pass S
         │                             join → open container: enter (:join t)
         │                                    window: stack under cross-rule
         │                                    minimised: pass (F1)
         └─nil─► climb-beside ─nil─► wrap-root   (shared stops: F4)

- Accordion takes `default-step`; `accordion-step` (ISS-036) and
  `enter-neighbour` go. No-axis rules never stack: join takes their step as move.
- One seam, `(cross-rule container side)`: strip → column rule; axis rule →
  share rule across it; no axis → `side-rule`. Used by split
  (`insert-beside`), `group`'s default, and join's stack (F9). `wrap-root` keeps
  `side-rule`: it wraps the old root, whose column rule is beside the point.
- Tab bar (`tabbed-step`, `tabbed-entry`) as built-in tabbed traits:
  independent, promoted first (its own slice).
- Column rule: style key `:strip-column-rule`, root `:column-rule` overrides.
  Tree edits are pure and style-blind, so the command layer resolves it and
  passes it in as with `*entry-policy*`; `tree-insert` (the split-hint path)
  takes no inputs today, so it needs threading. The main design question.
- One command shell for move and join: embed edge (F2), `settle-run` (F3),
  root-only refusal (F4).

Decisions owed (lean in brackets):
- D1 Does plain move ever enter? The prototype leaves master-stack entering.
  [never; join is the way in]
- D2 Plain move in an overlay: walk order or leave? [leave]
- D3 Join towards a minimised neighbour. [pass it]
- D4 Stacking along a column's own axis (F10). **Settled (user, 2026-12-21):**
  keep the rule (join stacks across P's axis; in a `share-v` column that makes
  a `share-h` pair), except where the stack would nest inside a container of
  its own rule: then flatten. That happens when the pair was all of P (P
  dissolves) and P's parent has the stack's rule; the pair is spliced into
  the parent in P's place, in stack order. F10: `(share-v a (share-h b c))`,
  b joins right → `(share-v a …b, c in stack order)`, not a nested `share-v`.
  If P keeps other children, no nesting arises and nothing flattens.
  Prototype: `stack-with` in `join.lisp` (group, then `tree-unwrap` the
  stack when its parent has its rule; the three end at equal weight).
- D5 Where the column rule is resolved. [command input; root param, then style]
- D6 Ship default join bindings? [yes; no test reads them]

Records: a DEC for move/join superseding DEC-024 and ending ISS-036's
accordion-only scope; DEC-175 amended for join; DEC-222 applied to the column
rule; a DEC for the tab bar as tabbed's axis; a DEC for the column rule.
SPEC-002 § Directional movement rewritten; DEC-026 unchanged (one-tab tabbed on
leave), stated. Tests flip in `t/direction.lisp` (e.g. `share-h a (share-v b
c)`, a right no longer enters); new ones are pure `tree-move` tables.

Shape: the tab-bar slice now; after the trial, one slice, phases (1) mode in
`take-step` + accordion collapse + stops, (2) `cross-rule` + column rule,
(3) command shell + bindings, (4) spec/DEC reconcile. If D5 grows, the column
rule becomes its own card.

## Note (2026-12-21, SL-044 reconcile, RV-269 F-2)

SL-044 promoted the tabbed part of the trial (DEC-392), and the `tabbed-step`
and `tabbed-entry` prototype is gone from `join.lisp`. `+tab-bar-axis+` does
not make tabbed an axis rule: the `cross-rule` sketch reads `rule-axis`, which
stays nil for tabbed. D2 (overlay) stays open here.

## Note (2026-12-21): promoted to SL-046

The user promoted the trial. SL-046 carries it; its design inquiry settled the
decisions owed above, in places against the leans and the prototype: DEC-400 to
DEC-412. The prototype stays in the config until SL-046 ships.

## Done (2026-12-22, SL-046 reconcile, REV-051)

SL-046 shipped it: join, the column rule and their keys (DEC-400 to DEC-413). The
config prototype is retired. Join into an embed is IMP-210.
