# SPEC-002: Arrangement engine

The arrangement engine edits layout trees and turns them into plans. A tree
records the grouping, order and weights of the windows. A plan records
where the windows go and which ones are visible.

The engine works on values. It returns an edited tree or a plan to its
caller. The WM process holds the current tree and plan and sends requests
to river (SPEC-001). A command that needs current geometry can evaluate a
fresh plan before the next arrange step. PRD-002 defines the layout and
geometry terms. ADR-004 sets the model, and ADR-005 defines the future
model with one tree per cell.

## The layout tree

A layout tree has a root container. Each container has an ordered list of
children, a rule that places them, and its params: one property list of
settings per rule the container has used, keyed by the rule's name as a
keyword (DEC-206, DEC-207). A rule, its reserve function and its handlers
see only the current rule's params. A child holds a window, another container or an embed, a positive
rational weight, the occurrence's marks (zoom, ADR-004; minimised, below) and a width. A share
rule interprets each weight relative to the weights of its siblings.

A param's value comes from the first of three sources that has its key, a nil
value included (DEC-501, DEC-502):

1. the **stored entry**: what the container keeps for its current rule
   (`stored-rule-params`);
2. what the rule derives from the style, by its `style-params` trait;
3. the rule's **defaults**: its plist in `*rule-defaults*`, which config changes
   with `(setf rule-default)`.

`params-in-effect` lays the three over each other for the evaluator, which has the
style. `rule-params` gives the same without the second source, for handlers, edits
and motion, which read no style-derived param. A rule function is handed its params
and never reads the table. A writer names one param (`container-with-param`), so no
default is ever stored (DEC-504). A stored value equal to the default stays when the
default changes; clearing it makes the container follow the default again.

The width is nil or a positive rational: the child's width as a column of a
strip (`run-h`), as a fraction of the viewport, which is the padded area. Nil
follows the root's default. Weight and width are independent, and every child
keeps both whatever its container's rule is, so a strip that becomes a share
container and then a strip again has its widths back (DEC-306).

```
container = (id, rule, params, children)
child     = (item, weight, marks, width)
item      = window | container | embed
```

**Embeds.** An embed is a leaf that holds the ids of a context and of a monitor,
and nothing else (DEC-481, DEC-519).
It has a weight, marks and a width, as any child has. It is no window:
`tree-windows` and `item-windows` pass over it, and `tree-embeds` finds it. The
evaluator never meets one. `shown-tree` first answers the tree to lay out, in which
the tree of that context's cell on that monitor, the embed's *home*, stands in the
embed's place:

- without the windows the host holds itself, tiled or floating (DEC-482);
- without any embed of its own, so no cycle can arise;
- under `run-rule`'s answer when its root's rule is root-only, so a strip is laid out
  as a share.

That container is an `embedded`, which keeps the context's id and the monitor's
for chrome. It stays
when one window is left in it, since it marks the embed's place. An embed with nothing
to show is left out. A window that two embeds would show is the first's, in tree
order (DEC-487). A tree without embeds is its own shown tree (`eq`). SPEC-003 § Embeds says what
reads the shown tree and what reads the stored one.

**The minimised mark.** Marks are a property list, keyed by `mark-key`: the two
zooms and `:minimised` (value `:on`; absence means open; DEC-325). Minimised is not a
zoom, so nothing that loops over zooms sees it. Containers may carry it, and
`reitem` keeps it on a container child while it drops zooms (REV-043, SL-036). What
an edit does to the mark:

| Edit | The mark |
|---|---|
| An edit inside a minimised container | Stays on the container. |
| A minimised container collapses into its last child | Moves to that child. |
| Move or swap within a context, float or tile | Travels with the item. |
| Group a run | Members keep theirs; the new container has none. |
| Unwrap | The container's mark goes; its children keep their own. |
| Move to another context | Removed, also inside a moved container: arrivals land open (DEC-326). |
| Detach | Goes with the occurrence. |

`tree-set-marks` writes through `replant-child`, so minimising or restoring
rebuilds only the path to the child and normalises nothing elsewhere.

`suppressed-windows` (tree and floats) answers the windows that are minimised or lie
under a minimised container, in tree order and then stored order. `open-windows`
answers the windows of one item that are neither minimised nor under a minimised
container within it. Both are pure, and every reader that chooses a window uses them
(DEC-328). Suppression is not visibility: a window behind another tab is hidden, not
suppressed, and a shaded float is suppressed though its bar shows. Membership is
unchanged: a suppressed window still belongs to its cell.

Tree values have read-only slots. The container constructor copies its
params two levels deep (the outer list and each entry) and its children
list. Readers return the stored lists, which callers
must treat as immutable. Edits rebuild the affected paths and share the
rest. A path to a window is its *lineage*, ordered from the window back to
the root. A window can occur at most once in a tree.

Tree edits preserve canonical form (REQ-037). The `normalise` pass works
from the leaves up. It drops empty containers and replaces a transparent
container with one child by that child's item. The item inherits the weight
and the width, nil included, of the place the container held.
The root always remains, including when empty. An edit that changes nothing
returns the original tree by identity (`eq`).

**Container ids.** A container's id is opaque to the engine and compared
with `equal` (DEC-090). Layout edits never mint ids. Edits that rebuild a
container (rule, param, weight or width changes; inserting, removing or reordering
children) keep its id. `normalise` drops the id of a container it removes or
collapses. A group made by `tree-group` or a beside insertion has no id.
`stamp-ids` then gives an id to each container that has none, parent before
children, and returns the tree itself (`eq`) when every container already has
one. The cell stamps every tree it stores (SPEC-001; DEC-084). One minter,
owned by the window manager, issues every container and window id, and its
set of issued ids only grows (DEC-085). `find-container` is the one lookup
(DEC-086). Identity follows the path taken: grouping all children of a
transparent container under a new rule mints a new id, while `tree-set-rule`
keeps the old one (DEC-087).

Container-level edits accept `:root` or a window that identifies its
immediate container (REQ-036). Window-level edits take a window. An absent
window leaves the tree as it was. A `nil` edit target, or `:root` where a
window is required, is a type error.

## Rules

A rule is a pure function named by a symbol. Each evaluation calls the
symbol's current function, so redefining a rule at the REPL takes effect on
the next evaluation. The symbol needs no separate registration
(PRD-001 REQ-001, REQ-034).

```
rule(children, params, rect, active) → one placement per child, in child order
placement = (rect, visible-p, optional bar request)
```

The evaluator passes the *active child*, the immediate child that holds the
most recently focused window in that container. With no history match it
passes the first child. This gives rules the focus information they need
through an argument. Rules use exact rational geometry and leave window
rounding to the evaluator. A placement can request a title of a given height
or a strip that fills the folded tile's inset box and hides its subtree (DEC-231).
A strip request also names an orientation, `:horizontal` or `:vertical`, which
follows the axis along which the child collapsed (DEC-324).

The evaluator checks the entire result before using it. The rule must
return a proper list with one placement per child. Each rect's position,
size and far edges must fit signed 32-bit integers after rounding.
An invalid result signals `invalid-placements` with the rule's name.

### Minimised children

A minimised child takes a fixed extent and the open children share the rest by
weight, in child order (DEC-316). `bar-extent` gives the extent: the style's bar
height plus `:bar-room` (the insets a tile has along the axis), at most an equal
share of the rect, floored at 0 because the room is negative where boxes share a
border, and 0 where the bar height is 0. With every child minimised the bars lie at
the start of the rect. The values `:bar-height` and `:bar-room` reach `share-h`,
`share-v`, `master-stack`, `grid` and `run-h` through `:style-params`, so a rule still never
reads the style. A container's own `:bar-height` param wins.

The `:collapses` trait says that a rule places its minimised children itself. All
built-in rules declare it. For a rule without it, the evaluator replaces each
minimised child's placement by a bar at the top of its slot, even when the rule hid
the child, so a user rule works unchanged but frees no space.

| Rule | A minimised child |
|---|---|
| `share-h`, `run-h` | A narrow column with a vertical bar; `run-extent` sums the real widths. |
| `share-v` | A row with a horizontal bar. |
| `accordion` | One of its folded strips, never the open child. |
| `tabbed` | Still a tab; its content is never shown. |
| `overlay` | Hidden, with no bar. |
| `master-stack` | A row in a side column. |
| `grid` | A narrow column with a vertical bar in its row. A row with no open child is a bar high, its horizontal bars side by side, and the other rows share its height. No child changes row. |

A container whose rule shows one child at a time (the `stacked-p` trait: `tabbed` and
`overlay`) has only an empty pane to show once no window in it is open. Its parent then
treats it as a minimised child, so it folds to a bar, and a floating one shades to its
bar. The fold is derived, never stored: `minimised-p` is true of a child with the mark
(`marked-minimised-p`) or with such a container, so the container unfolds as soon as a
window in it is open. A container at the root has no parent to fold it and keeps its
tab bar over an empty pane.

`recent-child` falls back to the first open child that holds an open window, then to
the first open child, then to nil, so a tabbed container never hides an open window
behind a group of minimised ones.

### Rule traits and handlers

Traits live on the rule symbol. The share rules and default handlers use
the axis, and normalisation uses the transparency flag. Traits can also
name custom handlers, a mirror function and a reserve function. The
`child-insets` trait names a function of the params and style: the insets a
rule's children give up once, at the container's edge, in place of their own
leaf insets. A rule symbol with no traits
has no axis or reserve, keeps single-child containers and uses the default
handlers. A share rule needs its axis to place children. The `root-only-p`
trait marks a rule allowed only at a cell's root (DEC-217, DEC-222). The
`weightless-p` trait marks a rule that ignores its children's weights: `run-h`,
`grid`, `tabbed`, `overlay` and `accordion`. It may instead name a function of the container
and some of its items, true when the weight of one of them is ignored: `master-stack`'s
answers whether its master is among them (ISS-063).

A rule handler answers for its own container. It names children of that
container. The tree edit interprets the answer and handles movement
between containers (REQ-035).

| Handler | Arguments | Answer |
|---|---|---|
| `move-edge` | `(container child edge delta)` | The replacement container. Returning the original container claims the edge and stops the move. `nil` passes the edge up. |
| `step` | `(container child side &rest inputs)` | `(:swap sibling)`, `(:before sibling)` or `(:after sibling)`. `nil` means there is no step here. `(:replace CHILDREN KEY VALUE ...)` reorders the container: CHILDREN are its children in a new order, and each KEY is a param to store as VALUE; with none, the params stay (DEC-205, DEC-504). The edit builds the container itself and signals an error unless CHILDREN are the container's children, each once, and the changes come in pairs. |
| `beside` | `(container child side &rest inputs)` | `(:before child)` or `(:after child)`. `nil` means this container has no place on that side. |
| `entry` | `(container side &rest inputs)` | A container position: `:first`, `:last`, `(:before child)` or `(:after child)`. |

Default handlers use the rule's axis. Along it, a step goes to a
neighbour, a beside answer gives a container position relative to the
child, and entry uses the near end. Across it, entry follows the caller's
entry policy: after the last open child (`:last`, the default) or after the most
recent one (`:after-recent`; DEC-403). Without an axis, the default step handler
uses child order, the beside and edge handlers have no answer, and entry is after
the most recent open child whatever the policy. `overlay` names a step handler
that answers nil on every side (DEC-401). `tabbed` names its own step and entry handlers,
`tabbed-step` and `tabbed-entry`: the default handlers run along its tab bar's
axis, `+tab-bar-axis+` (horizontal), so a step goes to the neighbouring tab on
the left or right and has no answer above or below, and a newcomer from the
side enters at the near end of the bar (DEC-392). One from above or below enters
after the most recent open tab, whatever the policy (DEC-403). Directional handlers
accept additional keyword inputs. `recent-open-child` reads the focus history
(`:history`), through `recent-child`, the same derivation the evaluator uses for
the active child. `entry-predecessor` reads the entry policy (`:entry-policy`),
which governs one thing: where a join puts a window into a container across its
axis (DEC-404).

Two more traits name functions that an edit calls:

| Trait | Called as | Answer |
|---|---|---|
| `cross-rule` | `(params)`, those of `rule-params` | The rule of a container made beside a child of this one (`beside-rule`). Nil leaves the choice to the edit. Only `run-h` declares it (DEC-410). |
| `refit` | `(container from &key exit &allow-other-keys)` | CONTAINER, with its params changed so that the windows FROM showed stay where they were. It is called when children are gathered into one or spread out of one, when an item enters, when a join merges two children, and when an item leaves a child to stand beside it; then `:exit` is the side it left by. A handler must accept other keys. Only `master-stack` declares it. |

The defaults below are the shipped values of `*rule-defaults*`. A rule derived from a
built-in takes that rule's defaults explicitly, as it does its traits; without them it
fails, in its cell alone, where it needs a param that is missing.

| Built-in rule | Placement | Axis and transparency |
|---|---|---|
| `share-h` | Side by side, with widths by weight | Horizontal, transparent |
| `share-v` | Top to bottom, with heights by weight | Vertical, transparent |
| `master-stack` | Three columns: a left stack, the master, a right stack. `:left-max` caps how many stack children sit left of the master; `:all` puts all of them there, and `:auto` (the default) puts one there once the stack holds more than two, so that the master is then centred, and none before (IMP-255). The master takes `:ratio` of the width (default 1/2); the side columns share the rest equally, and each shares its height by weight. A lone child fills the rect. | No single axis, transparent |
| `grid` | Rows of equal cells, filled left to right; weights are ignored. A row holds `:columns` children, or, unless that is a positive integer, the square root of the count rounded up, minimised children counted. A short last row stretches to the full width. A step swaps with the neighbour in the row, or with the cell of the next row that the child's centre falls in, the left one on a tie; at the grid's edge there is none. A window that leaves a container in a cell takes a cell of its own beside it; anything else placed beside a cell divides it. | No axis, transparent |
| `overlay` | All children get the full rect. Only the active child is visible. | No axis, keeps one child |
| `tabbed` | Same visibility as `overlay`, in the rect below a reserve for its tab bar. Its step and entry handlers run along the tab bar (`tabbed-step`, `tabbed-entry`; DEC-392). | No axis, keeps one child |
| `accordion` | The active child takes the remaining height. A bar for each child retains tree order above and below the open content. Render reads two params that the rule does not: `:duration`, how long a fold takes, in milliseconds (default 220; 0 turns it off), and `:easing` (default `:expo-in-out`), one of `*easings*`. With any other value it opens at once, with a warning (DEC-486). | Vertical, keeps one child |
| `run-h` | Columns left to right from the rect's left edge, each with the rect's full height; weights are ignored. A column is as wide as its own width, else the root's `:width` (default 1/2), times the rect's width, and is shown at most 2 rects wide. The cap changes no stored width. The strip may run past the rect's right edge. The camera step follows the focus and keeps the view within the strip, whose extent is the sum of the widths shown. It also reads three params that the rule does not: `:margin` (default 32 px); `:centre`, when the focused column is centred: `:never` (the default, and for any other value), `:always`, or `:on-overflow`, when it and its neighbour on the side the focus came from cannot share the viewport; and `:centre-fitting`, which centres a strip that fits (default nil). Where the root gives no `:centre` or `:centre-fitting`, the style's `:strip-centre` and `:strip-centre-fitting` stand (`run-params`; shipped `:never` and nil). A centred column may show space beyond the strip's ends; a column wider than the viewport is always followed (IMP-163). While a seat is selecting, the camera instead follows its run's far end, whatever `:centre` says, unless that item is wider than the viewport or a strip that fits is centred (IMP-175). Render's motion step reads two more that the rule does not: `:duration`, in milliseconds (default 180; 0 turns the slide off), and `:easing`, `:cubic-out` (the default) or another of `*easings*`: `:linear`, `:cubic-in-out`, `:expo-in-out`. With any other value the strip moves at once, with one warning for that scroll (DEC-330, DEC-342). Edits read one more, `:column-rule`: the rule of a column made in the strip, `share-v` by default. A stored nil and a root-only rule give `share-v` too (DEC-410, DEC-413, DEC-503). | Horizontal, keeps one child, root only |

In `master-stack` the master is the first open child. The others are dealt left
and right in child order under `:left-max`, minimised ones counted, so minimising
does not move windows between columns (DEC-343). A side column is laid out only while
it holds an open child; with no open child on either side, one full-width column
holds all children. `master-columns` answers the columns dealt and serves
`master-stack-refit`, `master-stack-mirror` and `column-top`, which decide what
`:left-max` means. `master-stack-columns` answers the columns laid out and serves
the rule and its step and edge handlers. `with-master` rebuilds children with the
master back at its index, or before the first open child, so no edit promotes
another window.

`master-stack` supplies all four handlers and a mirror, written once over
its columns. A column window's step towards the master swaps with it; the
master's step towards a column swaps with that column's most recent open child,
whatever the entry policy (DEC-404).
A step off the top or bottom of a side column hops to the same end of the
other column when that column holds a window and its own holds two,
answering `(:replace …)` with the new order and cap. Entry is first from every
side, so the newcomer is the master (DEC-403). Beside the master, a newcomer goes
to the top of the column on its side if that column will exist once it is in;
otherwise it becomes the master (IMP-120). A window that leaves the master's
container goes to the top of the column on the side it leaves by, and is the
master when it leaves nothing open behind. Its
edge handler moves the divider (both dividers when centred) or trades
height inside a column (DEC-022, DEC-024). Its mirror swaps the columns and
keeps the master (DEC-209). An edge move on an `overlay` or `tabbed`
child can pass through to the parent.

An edit inside a master-stack keeps the open windows it does not involve in the
column they were shown in (DEC-413). `master-stack-refit` changes `:left-max`
to the new left count, or to `:all` when that is the whole stack, and only when
the count shown would otherwise be wrong. Nothing is refitted when an item leaves the
master-stack altogether, as when a window closes. A selection of several that passes only
minimised children keeps every open window in its column too: it is refitted from the
container it was gathered out of (ISS-064). One that passes an open window lands in one
column.

`run-h` names one handler, `run-move-edge`, which edits widths (DEC-306,
DEC-308). Its delta is a fraction of the viewport, and it works from the widths
shown.

| Edge of a column | Answer |
|---|---|
| Right | The column alone gets wider or narrower. |
| Left | The column trades width with the one before it, and the sum of the two stays. The first column claims the edge and keeps it where it is. |
| Top, bottom | `nil`, so the edge passes up. |

No move takes a column below the minimum share or above 2 viewports. A column
already below the minimum can only grow. Only a column that changes stores a
width, so a move that does nothing leaves a default width a default.

`run-h` also names a function for the `run-edge` trait: for a selection of
several columns, the left edge is the first column's and the right edge the
last's. Its top and bottom do nothing (DEC-309).

### Reserve functions

A reserve function takes the params its rule is called with, the rounded container rect and the
style. It returns two integer rects, the reserve and the remaining
content, or `nil` for both when the rect is too small to hold a reserve.
The evaluator validates that both rects fit inside the container and
can be sent to river. It publishes the reserved band in the ordered plan bar
list and passes the content rect to the placement rule. The optional
`style-params` trait derives call-local params from the style (see "The layout
tree"). Saved state holds the stored entries only. `tabbed` reserves a strip
at the top of the container's inset box (see "From tree to plan"). A stored `:bar-height` takes precedence over the style's
bar height (DEC-036, DEC-039), and the style's over a default.

## Tree edits

The cell calls these pure edits through `edit-tree`, or, for a move between two cells, `edited-tree` and `store-edited-trees` (SPEC-001).

| Edit | Effect |
|---|---|
| `tree-insert` | Add an item (a window, or a container with its structure, inner weights and id) with weight 1. Tree positions are `:first`, `:last`, `(:before window)`, `(:after window)`, `(:beside window side)` and `(:first-in window)`, the first child of the window's container (the `:first-in-focused` new-window policy). An absent reference uses `:last`. An item already in the tree leaves the tree as it was. The result is normalised, so a container that arrives with one child under a transparent rule collapses to that child. |
| `remove-item` | Remove any item, a window or a container; not normalised. The tree itself when the item is absent. |
| `tree-remove-windows` | Remove the named windows and normalise once. Other weights stay as they were. |
| `tree-swap`, `tree-to-end` | Reorder within one container, keeping the children's weights; the item may be a window or a container. A swap at an end moves the item to the other end, the others keeping their order. `tree-to-end` moves it to `:first` or `:last`, or, already there, swaps it with the one child beside it. |
| `container-rotated`, `container-mirrored`, `container-equalised` | Container functions: rotate the children one place (the far end wraps round), reverse them, or set every child's weight to 1. `rule-mirrored` mirrors as the container's rule says: its `mirror` trait, else `container-mirrored`. |
| `tree-set-rule`, `tree-set-param`, `tree-clear-param` | Set the container's rule symbol, or store or remove a param in the current rule's entry. A removed param follows the style or the default again. A rule change keeps every rule's entry, so a rule finds its params intact when the container returns to it. `tree-set-rule` applies `container-with-rule`. |
| `left-max-adjusted` | A master-stack with its visible left count moved by a delta, clamped to the stack and stored as `:left-max` (`:all` at the top; nothing when the default shows that count, so that the container follows it again, as after every edit that sets the count: `left-max-showing`, IMP-255); the container itself when the count does not move. The `adjust-left-max` command applies it to the nearest master-stack at or above the selection's container (DEC-208). |
| `tree-group` | Replace the incumbent's place with a container holding the members in the supplied order; the incumbent is one of them (PRD-002), and none lies inside another (ISS-044). Move the other members there from their former containers. |
| `tree-move` | Take one directional step: past the neighbour, whatever it holds, or out of the container (DEC-400). |
| `tree-join` | Take the same step, but go together with the neighbour: into an open container, or into a new stack with a window. |
| `travel-selection` | Take a seat selection one step by either edit. Several items travel as one. Where they leave their container they stay one item, arranged as they were (`run-rule`) and with its params. They are spread out again when they never left it, when they left for an outer container of its rule, and when that rule is root-only (DEC-408). |
| `tree-move-edge` | Move an edge in the nearest container that can answer for it. |
| `tree-cycle-column-width` | Give the column of a strip that holds a window its next preset width (DEC-310). The presets are the root's `:widths` param, or the list the caller passes when the root has none. They are distinct positive rationals of at most 2, and nil turns the edit off. The step goes in list order from the width shown, and to the first preset from a width not in the list. The second value is `:changed`, `:unchanged` or `:invalid-presets`. |

**Widths.** An edit treats a child's width as follows (DEC-307, DEC-313):

| Edit | Width |
|---|---|
| Reorder, rotate, mirror, a move to an end | Travels with the child, as its weight does. |
| `tree-swap-items` | Stays with the place, as the weight does. Marks go with the item. |
| Equalise, or a spread of weight | Kept. Only weights change. |
| A new occurrence in a container (insert, entering, climbing) | Nil. |
| A join | The container joined, or the new stack, has the neighbour's width and weight in its place. Inside, the joining item is at nil and weight 1, and in a new stack so is the neighbour (DEC-405). |
| A group | The group takes the incumbent's width, nil included. Members from the incumbent's container keep their widths inside, and other members get nil. |
| Unwrap | The children that take the container's place keep their own. |
| Wrapping the root | Nil for both new children. Widths inside the old root stay. When only one child is left there, the old root collapses and that child gets nil. |

**Container edits through a selection.** `edit-container` resolves a
target to a lineage, and `edit-lineage` applies a container function to the
lineage's first item, then replants and normalises. The seat selection's
container edits take the same path: `edit-through-selection`
(`src/model/selection.lisp`) resolves the selection to a lineage, calls
`edit-lineage`, and returns the selection kept for the new tree. The kept item
is the old item if it survives, else what took its place (DEC-277; DEC-073's
landing on the replacement). The command then carries the kept selection from
the edit's tree to the tree the cell stored, only from that exact stamped tree,
by the item's place on its window's lineage (`selection-in-tree`, DEC-276). A
selection that another edit voided stays void (ISS-037).
`set-rule` and `cycle-rule` act on the current seat's selection by default.
An explicit DEC-020 target goes through `edit-container` and voids the
selection.

**Insertion and grouping.** The insertion hint is a model value,
`(hint target side)`, read through `hint-target` and `hint-side`. The cell
stores it, and `policy-position` turns it into the tree position
`(:beside window side)` when it matches. The hint matches if its window has
the primary seat's focus at adoption. The first adoption consumes the hint
(DEC-025). Without a match, the new-window policy (`*new-window-policy*`)
chooses after the focused window, first or last.
A beside insertion asks the target window's container for a container
position. If it gets `nil`, it groups the two under the container's `cross-rule`
answer, which in a strip is the column rule, else under `share-h` or `share-v` for
that side. So a split, an edge drop and a window leaving an embed (a leaf that shows
another context) make a strip's columns by the column rule, as a join does.
`tree-group` and a drop on a title or tab bar do not ask it (DEC-411).

A group takes the sum of the weights of members that were in the incumbent's
container. If at least two members came from that container, they keep their
weights inside the group. All other members get weight 1. Where the
incumbent's container ignores the weight of a member (the `weightless-p` trait: any
member of a strip, the master of a `master-stack`), the group
takes the incumbent's weight alone and every member gets weight 1: weights that
show nowhere would otherwise grow with each group and show inside it. The
temporary group of a run edit keeps the sum and the members' weights, because
it is spread out again. A
single-member transparent group is a no-op. Regrouping all children of a
non-root container under its existing transparent rule, in the same order,
is also a no-op. See DEC-026 and its SL-004 amendment.

**Directional movement.** `tree-move` and `tree-join` share one path,
`tree-travel`, and differ only where a step names a sibling. First ask the
window's container for a step. A move passes the sibling it names, a window or a
whole container, and the siblings keep their weights (DEC-400). For a join it
depends on the sibling:

| Sibling | Join |
|---|---|
| An open container | Enters it, at the container position its entry handler gives. |
| A window | Makes a new stack in its place, the sibling first (DEC-406). The stack's rule is the container's `cross-rule` answer, else the share rule across the direction of travel. |
| A window, where the container shows one child at a time | Passes it, as a move does (DEC-407). |
| A minimised item, or an embed | Passes it (DEC-402, DEC-409). |

The container the two share takes the earlier of their two slots, so a pair with a
master is the master (DEC-407). A new stack that would stand for its container
inside one of the stack's own rule is merged into that one (DEC-413).

If the first handler returns `nil`, ask each ancestor's beside handler in turn for a
place next to the subtree the window came from. Entering or climbing inserts
with weight 1. With neither a step nor a climb, a move or a join wraps the root: a new root
of the side's rule holds the old root and the item, both at weight 1. It does so
unless the side runs along the root rule's axis, the rule is root-only
(`run-h`), or no other window remains; then the tree is returned unchanged, and
the command may take the item to the next output (SPEC-003 § Going to the next
output). A
rule with no axis (`master-stack`, `tabbed`, `overlay`) wraps on every side, and
a transparent one left with one window collapses (DEC-175 as revised, IMP-120).

Inside `tabbed`, a move or a join follows the tab bar, which is drawn across (DEC-392).
Left and right step between tabs and leave the tabs at the bar's ends; up and
down leave the tabs, above or below, through the climb or the root wrap. A
newcomer travelling left enters as the last tab, travelling right as the
first, and from above or below after the recent tab. A move passes the next tab,
whatever it holds. A join goes into a tab that holds a container. Only tabbed's handlers and `reach-step` (DEC-391)
read the bar's axis, `+tab-bar-axis+`. `rule-axis` of `tabbed` stays nil, so
placement, beside, edge moves and the wrap are unchanged, and a tabbed root
still wraps on every side. A move or a join leaves an `overlay` on every side (DEC-401).
Directional movement edits the tree and leaves each seat's focus history as
it was.

**Edge resize.** Offer the same delta, a fraction of the answering
container's extent, from the nearest container up. A strip's extent is the
viewport, not the length of its columns. The first handler to
claim the edge can move it or keep it where it is. The default handler
trades weight between neighbouring children along the rule's axis.
A side at or below the minimum share (1/20 by default) can only grow.
When an ancestor answers, the resize acts on the subtree holding the
window.

## From tree to plan

`evaluate` takes a tree, usable area, focus history and style. The WM
process supplies these inputs. The evaluator walks the tree in order.
It skips empty containers, derives each active child from the supplied
history and propagates visibility from parent to child.

The evaluator first insets the usable area by the style's padding. A rule
with a reserve places children in its content rect. Other rules receive
the exact rational rect passed down from the parent.

At a window leaf,
the evaluator rounds all four tile edges once, a half always up. Share rules
then have adjoining tile edges at the same pixel, a whole extent stays whole
wherever it starts, and equal extents differ by at most one pixel.

A tile's inset box is the rounded tile less its share of the inner gap and
its reserved bands. "Boxes, borders and gaps" below says how items share and
divide their boxes.

The effective style offers `:title-bars`, off by default, for tiles and floats.
An embed has a title whatever `:title-bars` says, with the name of its home, and
the connector after it (`X · DP-3`) when several outputs are connected, unless a
tab or a strip of the host names it already (DEC-485).
A tile's title is cut from its tile. A float's is added above its box, so it moves
and resizes no float, and it can lie off the screen.
A dialog that floats alone has a title only when `:dialog-title-bars`, off by default,
is on as well (`shown-float`, IMP-263). The dialogs are the windows with a parent, which the
WM process supplies (`wm-dialogs`); in a tile or a floating container one is titled as any
window is. A minimised dialog keeps its folded strip.
An explicit rule request takes precedence. The shared tab bar supplies the
immediate active pane title. Bar height, border and focused, active and
inactive title and strip colours come from the style. A label that is not
empty follows the style's `:title-badge`, when it has one (IMP-150). A window rect with no area is hidden. Hidden windows
keep their rects. A tile that rounds to no area has no title, strip or tab row, though a
border shared across no gap reaches back from it (ISS-053).

A minimised tile is a strip request in its slot. A minimised container is one bar
for everything inside it, labelled by `bar-caption-window`: its most recent open
window, else the most recent by stored order, else the first in tree order
(DEC-331). A shaded float gets a strip where its title is (above the box with
titles on, at the top of the box with them off); its stored box does not change.
The shaded bar is raised and hit like a visible float's, and casts no shadow.
Bars are drawn lying down; a vertical bar is the same picture turned a quarter
turn, with its border sides mapped accordingly. Every minimised bar and tab takes
the style pair `:bar-minimised` (fill and text), falling back to `:bar-inactive`
for a bar and `:tab-inactive` for a tab (DEC-346).

For example, `share-h` can divide a 100 × 60 area into two 50 × 60
tiles. With zero padding, an 8 px inner gap and a 2 px reserved ring,
each window rect is 38 × 48 with no borders. The border boxes are 8 px apart.
The two 50 px tiles still meet at their shared edge.

| Part of the plan | Contents |
|---|---|
| Window entries | One placement per window in tree order, with an integer window rect, a visibility flag and the widths of the container lines on its edges. |
| Container entries | One entry per non-empty container, parent before children. Each records the container, its rounded rect, its visibility, its active child, the rect its children are laid out in and the outline its border follows. |
| Bars | Ordered shared tabs, titles and folded strips. Each records its subject, bounds and reserve rect. The bounds are the inset box the bar shares with what it titles. A bar appears ahead of bars from its descendants. |
| Stacking | The owned focus history before suppressed windows are dropped. Floats stack by it, so a shaded float keeps its place. A dialog that floats alone comes before the windows of the float that holds its parent, so it is above it whichever has the focus (`stacked-above`, IMP-260). It is the `stacking` of the `plan-inputs` record (SL-036, CHR-048). |
| Dialogs | The windows that were dialogs, the `dialogs` of the `plan-inputs` record. |
| Style | The style used for the evaluation. Render uses it to derive chrome from this plan. |
| Classifications | Each classified window's values, by classifier name, as the WM process supplied them (DEC-498). Not limited to the plan's own windows. |
| Subject styles | For each window or container that a `:classified` entry changes, the style its bar, tab, border, rings and shadow are drawn with (`subject-style`). It differs from the plan's style in colours only, so no classification moves a window. A container takes only the bar and tab pairs of entries that rise (DEC-492). Any other subject is drawn with the plan's style. |

A container entry refers to a container in that plan's tree. A consumer
that tracks a container across edits uses its id. A shared tab bar uses
`(:bar id)`. A title or folded strip keys on its child's live window identity
or stamped container id, so folding keeps the child surface key (DEC-232).
Camera movement translates bars. Maximising rebuilds an eligible title at the
maximised bounds. Fullscreen publishes no bars (DEC-236).
An empty tree produces no entries. If evaluation signals an error,
the WM wrapper reports it and supplies an empty plan (SPEC-001).
Plan readers return stored values that callers must treat as immutable.

The plan a cell stores is its *target plan*: where everything rests. `frame-plan`
answers a plan drawn a number of pixels right of its rest. It shifts the tiles,
the container entries and their bars, leaves the floats and their titles alone,
and records the camera the tiles are then seen from. At an offset of 0 it answers
the plan itself. The WM process keeps the offset (SPEC-001 § Render sequence,
DEC-329). While an accordion folds, the plan it shifts is not the target but one
evaluated under `call-with-folds`, which places the accordion's children at their
eased edges.

### Boxes, borders and gaps

DEC-249 gives the reasons for this model.

```
tile → gap share and reserved bands → inset box → container lines → inner border → window rect
```

**One box.** A window with no bar fills its inset box. A window with a title
shares the box with it: the title takes the top of the box at the box's full
width, and the window fills the rest, flush below the title. A tab bar and the
window it directly titles share their container's inset box in the same way. A
folded strip fills its tile's inset box. Barred and unbarred windows therefore
keep the same distance from their neighbours. A maximised window and its title
follow this rule in the padded area.

**Borders.** The style has four, each off unless set:

| Style slot | Where it lies | Space |
|---|---|---|
| `:inner-border` | Inside the box, under the bars. A window below a bar has none along the bar: the bar's outline stands for it. | From the window. |
| `:outer-border` | Just outside the box, inside the rings. Also around a bar that titles a container. | From the tile if reserved. If unreserved, none, and other tiled boxes and bars hide it. |
| `:container-border` | Inside the edge of each nested container's box, under the bars. | From the windows on that edge. |
| `:embed-border` | A frame inside the edge of an embed's box, in place of its container border. The embed's title and all it shows, their borders included, lie inside it (`framed-tile`). | From the embed's tile. |

The bands outside the box are the outer border, then the style's rings. A bar's
outline and tab dividers are as wide as the inner border, or 1px with none. They
take the one `:bar-border` colour, or the inner border's unfocused colour if
that is unset, and do not follow focus. With neither colour they do not show. The container border is in the inner
border's colours, focused when the container holds the focused window. Without
an inner border there is none. The root container never has one.
An embed's title, and its tab when open, take the colour of its frame. A minimised
embed is a bar in the minimised colours, with no frame (DEC-485).

The container border moves no tile and no bar. A window gives up a line on each
side that its box shares with a container's box, so the lines of nested
containers lie side by side, outermost first.

**Shared borders.** With no inner gap, neighbours show one border and not two:
a reserved outer border, which then lies once between their boxes, or else the
inner border, over which the boxes overlap. Each tile's inset reaches back to
the left and above to make this so, and the padded area gives up the same amount
at its top and left. A reserved ring turns sharing off. Where inner borders and
container borders meet a bar, the bar wins, then the focused window, then a
container, then an unfocused window. The focused tiled window's rings are drawn
over all of these.

**Gaps.** `:inner-gap` parts the children of every container, and `:nested-gap`,
when set, replaces it for containers other than the root. A nested container's
children fill its box whatever the two gaps are. Two places take no gap:

- **Below a bar.** A container below a title or tab bar lies against it and
  shares its border, as a directly titled window does. A reserved ring still
  parts them.
- **In an accordion.** The accordion gives up the gap and reserved bands once,
  at its own edge. Its strips and open child abut and share the inner border. An
  accordion with no strips spaces its children as any other rule does.

## Plan queries and operations

`plan-placement` finds a window's placement. `plan-neighbour` finds a
visible window in a given direction from the starting entry, which can
itself be hidden.

First consider candidates whose centres are further
in that direction. Prefer those whose near edge reaches or passes the
starting window's far edge, and among these the ones that lie beside it:
whose extent across the direction overlaps its own. Within the narrowest of
these sets that is not empty, choose the closest centre by squared distance.
Ties go to the earlier plan entry. An empty candidate set gives `nil`
(PRD-001 REQ-014, REV-007, REV-069, DEC-018, DEC-027).

Both directional queries choose over **focus stops** (`focus-stop`): a place a
step can land, recording its subject (a window or a container), the window
choosing it focuses, its rect, and the container whose shared tab bar it is a
tab of, if any. One chooser, `step-towards`, applies the rule above to any
list of stops. `plan-neighbour`'s pool is the visible items, plus the folded
containers' strips under `:into-folds` (DEC-250).

`reach-pool` is the pool of reach (SPEC-006 § Reach), which can land on what
Super+arrow cannot see (DEC-359, DEC-367): each tab of a shown tab bar by its
tab rect, the active tab's replacing its frame; each folded or minimised
container's strip, standing for one stop; then each window frame no shared
tab bar frames, a minimised window's frame being its bar (`plan-item-frames`). A container's stop focuses its
most recent open window the cell owns (`subject-window`); a stop with no such
window is left out. `reach-step` measures from its subject's stop in the pool,
or the window's own placement when it has none (DEC-360, DEC-370). It offers
only stops in the window's layer, never the subject's own, and from a tab,
along its bar's axis, it chooses among that bar's tabs first (DEC-391).

`arrange-operations` proposes the size of every window entry with area,
including hidden windows, except suppressed ones: a placement's `suppressed-p` says
that the client is minimised, or inside a minimised container, so it keeps the size
it last had and gets a new one when restored (DEC-326, amending DEC-034 for these
windows). A window never proposed a size (`window-proposed-p`) is proposed 0 × 0 once,
so river starts it and the client chooses its own size. `render-operations` hides hidden entries and
shows and positions visible entries. If the client's reported size is
smaller than its planned rect, render centres it on that axis. If the size
is too large or unknown, render aligns it to the origin on that axis
(QUE-005). Render raises the focused window last among the windows if its
entry is visible. SPEC-001 owns the application of these operations and the
later chrome steps.

Commands use the invoking seat's focus as the starting point for directional
focus and grouping. They query a fresh plan, whose visibility uses
the primary seat's effective history (DEC-032). Move and join instead
pass the invoking seat's history and the entry policy (`*entry-policy*`)
to the tree handlers. The policy changes only a join.
The split command sets an insertion hint for the next adoption.

## Source boundaries and verification

The arrangement code lives in `orrery.model` (L1, ADR-003).
`src/model/tree.lisp` holds tree values and edits, the shown tree, and the insertion hint.
The rule contract, the defaults and the built-ins live in `rule.lisp`, `rule-defaults.lisp` and
`builtin-rules.lisp`. `side.lisp` holds the side vocabulary that rules and
edits share: `axis-step`, `side-rule` and `side-ordered`. Directional edits
use `direction.lisp` and `resize.lisp`. The evaluator and operation lists
live in `plan.lisp`, with rect arithmetic in `geometry.lisp` and style
values in `style.lisp`. The directional query `plan-neighbour` lives in
`neighbour.lisp` (DEC-068). Chrome is derived from the plan in `chrome.lisp`;
that, the chrome keys and the style value are SPEC-010's. `ids.lisp` holds `nanoid`
and the minter. `selection.lisp` holds the seat selection: what it stands
for, when it still applies, and the edits made through it. The seat that
stores it is SPEC-006's.

SPEC-001 owns the cell and protocol application.
`src/commands/commands.lisp` calls into the engine
and also implements input commands (SPEC-006).

| What to check | Evidence |
|---|---|
| Edit targets, canonical form, no-op identity and window membership | `t/tree.lisp`, `t/properties.lisp` |
| Container ids kept, dropped and minted; the minter | `t/tree.lisp`, `t/properties.lisp`, `t/ids.lisp` |
| Rule defaults, directional handlers and resize | `t/rules.lisp`, `t/direction.lisp`, `t/properties.lisp` |
| Result validation, entry coverage, rounding, padding, gaps and reserves | `t/plan.lisp`, `t/geometry.lisp`, `t/style.lisp`, `t/properties.lisp` |
| The shown tree, and an embed's frame and bar | `t/embeds.lisp` |
| Directional focus over the plan | `t/neighbour.lisp`, `t/properties.lisp` |
| Redefinition and size proposals at actual clients | `t/arrangement.lisp` against headless river |
| Chrome derived from the plan and applied to surfaces | `t/chrome.lisp`, `t/chrome-headless.lisp` |

The property tests check invariants over generated trees, alongside named
fixtures with exact expected answers (DEC-031). Generated edit sequences
run on a test WM (`make-test-wm`) through the real entry points: the
`split` command, `adopt-window`, and `cell-remove-windows` followed by
`forget-window` (DEC-071, DEC-075). The properties read snapshots of the
tree, the primary seat's focus and the cell's hint. The geometry and
handler agreement checks exercise the built-in rules. Rule authors are
responsible for ensuring their declared traits agree with what the rule
places.

Tests supply each shipped default they read, such as a policy, the rule
list, the minimum share, the style or a keymap (STD-001; IMP-036,
DEC-048).
`scripts/perturb-defaults.lisp` checks this: it runs both suites once for
each shipped default changed to another legal value.

## Concerns

- **Plan geometry (REQ-038).** Share tiles partition their input rect
  after rounding. Inset boxes then give up gaps and reserved bands, and
  with no gap they overlap by a shared border; window rects also lose the
  inner border and container lines. With a styled plan, the criterion about window entry
  rects partitioning the container is false. Evaluation also consults
  the current rule and reserve definitions and the table of rule defaults, so
  repeatability assumes that these and the traits stay fixed (REQ-034).
- **Handler fallback (REQ-035).** In a move or a join, a missing step
  starts a search using ancestor beside handlers. During beside insertion,
  a missing beside answer creates a group in place, by the `cross-rule` trait
  where the container's rule has one. The requirement's
  generic climb criterion needs both cases.
- **Rule changes (PRD-001 REQ-008, REQ-037).** Changing a nested one-child
  `overlay` or `tabbed` container to a transparent rule collapses it.
  The product criterion promises to keep grouping and restore the
  previous arrangement when switching back. After a collapse, the same
  window identifies its new parent. The selection design already accounts
  for this collapse (DEC-073).
- **Zero-area focus (RSK-001).** Insets and rounding can hide a window
  that still has keyboard focus. A directional query can start there.
  Unbounded user rules can also escape error containment (RSK-003).
- **Planned capabilities.** The shipped master is on the left.
  PRD-001 REQ-009 also calls for a right or centred master and
  configurable promotion of new windows to master. Floating windows
  arrived with SL-016 (REQ-016; pointer interaction is slice B, IMP-091).
  `run-v`, `grid` and multiple cells are future work.
- **Swap across containers (IMP-028).** IMP-028 asks how a swap across
  containers should preserve the sizes of the places involved.
- **Rule concept (CPT-003).** The concept still says `overlay` ignores edge
  moves and omits most handlers and reserves. ADR-004 §2 reflects the
  SL-004 and SL-005 reconciliations (REV-004, REV-005).
