<!-- doctrine:section sec-01 -->
## Overview

This slice gives the seat selection its structural verbs and adds the missing
ordering edits. A user can select a pane and move it, walk between sibling
panes, and reorder or even out one container's children.

**Current behaviour.** `select-parent` raises a selection and chrome outlines
it, but only `set-rule` and `cycle-rule` act on it. `move-*`, `swap-next`,
`swap-previous` and `promote` always take the focused window
(`edit-focused-window`, `src/commands/commands.lisp`). A swap stops at its
container's ends. A move with no place anywhere does nothing. There is no
rotate, mirror, equalise, demote or sibling focus.

**Target behaviour.**

| Family | Commands | Acts on |
|---|---|---|
| Movement | `move-*`, `swap-next`, `swap-previous`, `promote`, `demote` | the selected item: the outlined container, else the focused window (DEC-158) |
| Sibling focus | `focus-next-sibling`, `focus-previous-sibling` | steps from the selected item to its sibling and selects it (DEC-162, DEC-165) |
| Shaping | `rotate-next`, `rotate-previous`, `mirror`, `equalise` | the selection's container, as `set-rule` does (DEC-073, DEC-161, DEC-166) |

Two edits change for every caller: a sibling swap wraps (DEC-160), and a move
with no place wraps the whole arrangement across that side (DEC-164). The
root is never replaced by one of its children (DEC-174).

**Boundary.** Everything is a pure edit in `src/model/` plus thin commands
(ADR-003); edits return a new tree, or the same tree by identity when nothing
changes (ADR-004). The tree edits already accept a container as the item they
move (`tree-window` excludes only nil and `:root`), so container movement
needs no new tree edit: the work is in choosing the item and keeping the
selection. No protocol, plan or chrome code changes. The selection struct
stays private to `src/model/selection.lisp` (DEC-064).

**Terms.** An *item* is a window or a container, as a child holds it. The
*outlined container* is what a selection of level 1 or above stands for
(`outlined-container`). The *selected item* is the outlined container when
there is one, else the focused window. A rule is *transparent* when a
one-child container of it collapses into its child (`share-h`, `share-v`,
`master-stack`).

<!-- doctrine:section sec-02 -->
## The selected item and the kept selection

This section fixes which item each verb acts on and what the selection is
afterwards. Every later section depends on it.

### Two resolvers, two level policies

A selection stores a window and a level: how many containers above the window
it stands for. Two functions act through it, and they differ in what an edit
can do to that distance.

```mermaid
flowchart TD
  K[key press] --> C{command family}
  C -->|shaping, set-rule, cycle-rule| EC[edit-selected-container]
  C -->|movement| EI[edit-selected-item]
  EC --> ETS[edit-through-selection<br/>target: the selection's container<br/>level lowered by lineage shortening]
  EI --> MTS[move-through-selection<br/>target: the selected item<br/>level unchanged]
  ETS --> S[edit-through-seat-selection<br/>store tree in cell, re-stamp selection]
  MTS --> S
```

The diagram shows the one shared store step and the two pure functions above
it. `edit-through-selection` exists (DEC-073); the rest is new.

| | `edit-through-selection` (exists) | `move-through-selection` (new) |
|---|---|---|
| Target at level 0 | the container holding the focused window | the focused window |
| Target at level n ≥ 1 | the container at level n | the same container |
| Edit function | container → container | (tree, item) → tree |
| Level afterwards | lowered by the levels the edit removed from the focus's lineage | unchanged |
| Why | a rule edit can collapse the target itself | a move never rebuilds the item it moves |

**Why the level is invariant under a move (DEC-159).** The level is the
distance from the focused window up to the selected container. `take-step`,
`enter-container`, `climb-beside` and the root wrap all re-wrap the same item
in a new child; nothing between the focused window and the moved container is
rebuilt. `normalise` cannot collapse the moved container either: it was not
collapsible before the move and its children are unchanged. What changes is
the lineage *above* the moved container (it enters a sibling, its old parent
collapses, the root is wrapped), and the level does not count that part.

### `src/model/selection.lisp`

```lisp
(defun selected-item (selection tree focus history)
  "The item SELECTION stands for in TREE: the outlined container, else FOCUS
(nil without one)."
  (or (outlined-container selection tree focus history) focus))

(defun move-through-selection (selection tree focus history fn)
  "Apply FN, (tree item) -> tree, to the item SELECTION stands for. Returns
(values new-tree new-selection). NEW-SELECTION names FOCUS at the level
SELECTION resolves to, unchanged, and stores NEW-TREE and HISTORY. TREE and
SELECTION unchanged without a FOCUS."
  ...)

(defun selection-of (item tree window history)
  "The selection that stands for ITEM, WINDOW or a container holding it, in
TREE under HISTORY: WINDOW at ITEM's place on its lineage. Nil when ITEM is
not on WINDOW's lineage."
  ...)
```

**A void selection stays void.** `move-through-selection` builds the kept
selection from the *resolved* level (`selection-level`), not by copying the
stored one. A stored selection that no longer applies resolves to level 0. If
it were copied and re-stamped with the new tree, its old level would start
applying again and an outline would reappear on a container the user did not
select. `edit-through-selection` already builds its result this way.

### `src/commands/commands.lisp`

```lisp
(defun edit-through-seat-selection (edit)
  "Edit the current cell's tree by EDIT, a function of the current seat's
selection, the tree, the seat's focus and its stored history that returns
(values new-tree kept-selection). The new tree goes to the cell; the kept
selection, standing against the tree the cell stored (RSK-011), to the seat."
  ...)

(defun edit-selected-container (fn) ...)          ; unchanged contract, now over the above
(defun edit-selected-item (function &rest arguments)
  "Edit the tree to (FUNCTION tree item . ARGUMENTS), ITEM being the current
seat's selected item, and keep the selection (DEC-158, DEC-159)."
  ...)
```

`edit-through-seat-selection` is today's `edit-selected-container` body with
the call to `edit-through-selection` lifted out as the `edit` argument. It is
the only place that pairs `edit-tree` with `selection-in-tree`.

Callers after the change:

| Entry point | Commands |
|---|---|
| `edit-selected-item` | `move-*`, `swap-next`, `swap-previous`, `promote`, `demote` |
| `edit-selected-container` | `set-rule`, `cycle-rule`, `rotate-next`, `rotate-previous`, `mirror`, `equalise` |
| `edit-focused-window` (unchanged) | `grow-*`, `shrink-*` (`move-edge`), `group-*` |

### Boundary cases

| State | Movement | Shaping |
|---|---|---|
| No selection, or level 0 | acts on the focused window, as today | acts on the window's container |
| Container outlined | acts on that container; outline stays on it | acts on that container |
| Root outlined | same tree (`eq`); selection still stands | acts on the root |
| No focus | nothing | acts on the root |
| No seat | nothing | acts on the root |

The root cases need no code: `tree-move`, `tree-swap` and `tree-promote`
already return the input tree for an item with no holder.

<!-- doctrine:section sec-03 -->
## Ordering edits

All of these are in `src/model/tree.lisp`. Each returns its input by identity
when it changes nothing; `replace-children` already gives that for a child
list with the same members in the same order.

### Sibling swap wraps (DEC-160)

`swap-position` answers a place at the ends instead of nil:

| Children | Item | Direction | Position | Result |
|---|---|---|---|---|
| `[a b c]` | `b` | `:next` | `(:swap c)` | `[a c b]` |
| `[a b c]` | `c` | `:next` | `:first` | `[c a b]` |
| `[a b c]` | `a` | `:previous` | `:last` | `[b c a]` |
| `[a]` | `a` | either | `:first` / `:last` | `[a]`, same container |

At an end the item moves to the other end and the others keep their order, so
repeated swaps cycle the item through every place. Weights travel with their
children. `tree-swap` has no `:wrap` option; its only callers are the two swap
commands.

`swap-position` is exported and now never answers nil, so its docstring
changes, and the "unchanged when it gives nil" branch of `reorder-window`
goes: nothing reaches it.

### Promote and demote (DEC-160)

Promote and demote are one rule seen from either end: move to that end, or,
already there, exchange with the one neighbour. The neighbour is named by
direction (`:next` for the first child, `:previous` for the last), and
`swap-position` in that direction never wraps for a container of two or more.
For an only child it answers the end the child is already at, so the
container comes back by identity.

```lisp
(defun end-position (children child end)
  "Where CHILD goes to reach END (:first or :last) of CHILDREN: END, or, when
it is already there, the swap with the one child beside it: the next for
:first, the previous for :last."
  ...)

(defun tree-promote (tree item) ...)   ; end-position … :first
(defun tree-demote (tree item) ...)    ; end-position … :last
```

| Children | Item | `promote` | `demote` |
|---|---|---|---|
| `[a b c]` | `b` | `[b a c]` | `[a c b]` |
| `[a b c]` | `a` | `[b a c]` (toggle) | `[b c a]` |
| `[a b c]` | `c` | `[c a b]` | `[a c b]` (toggle) |

### Rotate, mirror, equalise (DEC-161, DEC-166)

Three container-to-container functions, named like `container-with-rule` and
applied through `edit-selected-container`:

```lisp
(defun container-rotated (container direction) ...)  ; :next or :previous
(defun container-mirrored (container) ...)
(defun container-equalised (container) ...)
```

| Function | `[a b c]` becomes | Weights |
|---|---|---|
| `container-rotated … :next` | `[c a b]`: each child takes its next place | travel with children |
| `container-rotated … :previous` | `[b c a]` | travel with children |
| `container-mirrored` | `[c b a]` | travel with children |
| `container-equalised` | `[a b c]`, every child at weight 1 | reset; no descent into child containers |

`:next` here matches `swap-next`: the last child's wrap under `swap-next`
gives the same order as one `rotate-next`.

None of them moves focus. A tabbed or overlay container therefore keeps
showing the same child, and in `master-stack` a rotation or mirror changes
which child is the master. Mirror reverses the visual order of `share-h` and
`share-v`; it does not put a master on the right (that is IMP-080).

**Equalise and identity.** `fresh-child` ("CHILD's item at weight 1") returns
CHILD itself when its weight is already 1. `container-equalised` is then
`replace-children` over `fresh-child`, and an already-equal container comes
back by identity. The other callers of `fresh-child` place the result in a
different child list, so sharing the struct is safe; children are immutable.

<!-- doctrine:section sec-04 -->
## A move with no place

The change is one new branch in `tree-move` (`src/model/direction.lisp`). It
applies to whatever item `tree-move` is given: a window or the outlined
container.

### Control flow

```mermaid
flowchart TD
  A[tree-move tree item side] --> B{parent's step handler<br/>answers?}
  B -->|yes| S[take-step]
  B -->|no| C{an ancestor has a place<br/>beside the subtree?}
  C -->|yes| CB[climb-beside]
  C -->|no| D{side across the root's axis,<br/>and the root has another child<br/>or the item is deeper?}
  D -->|yes| W[wrap-root: DEC-164]
  D -->|no| U[return tree, eq]
  S --> N[normalise]
  CB --> N
  W --> N
```

The first two branches exist and are unchanged. The third is new. A move that
has a place today gives the same tree as today.

### The wrap (DEC-164)

```lisp
(defun wrap-root (lineage child side)
  "The root of LINEAGE, (P . above), with CHILD, a member of P, taken out and
its item placed beside the whole arrangement on SIDE: a new root of SIDE's
side-rule holding the old root and the item, both at weight 1, the item first
for :left and :top. P is the root or any container below it. Nil when SIDE
runs along the root's axis, or when CHILD's item is the root's only child.
Not normalised."
  ...)
```

It reuses `vacate` (the old root without the item), `side-rule` and
`side-ordered`. "Across the root's axis" is `(null (axis-step (rule-axis
root-rule) side))`, which is true on every side for a rule with no axis. The
new root has no id until the cell stamps it; the old root keeps its id as a
child, and loses it only if `normalise` collapses it (DEC-087).

Rows by root rule. `→` is one press; `ms` is `master-stack`.

| Root | Item, side | Result | Note |
|---|---|---|---|
| `share-h [a b c d]` | `b`, down | `share-v [share-h [a c d], b]` | the decided example |
| `share-h [a b c d]` | `a`, left | unchanged | along the root's axis, at the end |
| `share-h [a b]` | `b`, up | `share-v [b, a]` | the old root collapses |
| `share-h [a, share-v [b c]]` | `c`, down | `share-v [share-h [a b], c]` | deep item; inner container collapses |
| `ms [m s1 s2]` | `m`, left | `share-h [m, ms [s1 s2]]` | three columns: `s1` is the inner master |
| `ms [m s1 s2]` | `m`, up | `share-v [m, ms [s1 s2]]` | |
| `ms [m s1 s2]` | `m`, right | as today: `m` exchanges with a stack child | the step handler answers; no wrap |
| `ms [m s1 s2]` | `s1`, up | `share-v [s1, ms [m s2]]` | top of the stack has no step |
| `ms [m s1 s2]` | `s2`, right | `share-h [ms [m s1], s2]` | |
| `ms [m s]` | `m`, left | `share-h [m s]` | the inner `ms` collapses; root rule changes |
| `tabbed [a b c]` | `b`, left or up | `tabbed [b a c]` | a rule with no axis steps by order; no wrap |
| `tabbed [a b c]` | `a`, left | `share-h [a, tabbed [b c]]` | first tab has no step; the tab leaves |
| `tabbed [a b c]` | `c`, down | `share-v [tabbed [a b], c]` | |
| `tabbed [a b]` | `a`, up | `share-v [a, tabbed [b]]` | `tabbed` is not transparent; it stays |
| any root `[a]` | `a`, any side | unchanged | the root's only child |
| `share-h [tabbed [a b c]]` | `c`, down | `share-v [tabbed [a b], c]` | a deep item in a root with one child wraps; the old root collapses |

The item takes weight 1 in the new root, as an item entering a container
does. Its old weight is not kept.

`master-stack` is the shipped root rule and has no axis, so in the default
layout every move that did nothing before now restructures the root. `overlay`
behaves as `tabbed`.

### No hoist, and no round trip (DEC-174)

`tree-move` never replaces the root with one of its children, and `normalise`
still never collapses the root. Two consequences follow, and both are
accepted.

**Moving the item back is an ordinary move.** It enters the old arrangement
through that container's entry handler, at weight 1, so it need not land
where it started:

| Start | Presses | Result |
|---|---|---|
| `ms [m s1 s2]` | `m` left, `m` right | `share-h [ms [m s1 s2]]` |
| `ms [m s1 s2]` | `s1` up, `s1` down | `share-v [ms [m s2 s1]]` |
| `share-h [a b]` | `b` up, `b` down | `share-v [a b]` |

**A one-child wrapper root can remain**, as in the first two rows.
`cycle-root-rule` then cycles the wrapper. This state already exists today:
a window that enters the root's only other child leaves it
(`share-h [a, T [b c]]`, `a` right, gives `share-h [T [a b c]]`, which
`t/direction.lisp` pins). Removing it belongs with the wider question of
automatic collapse, IDE-010.

### With an outlined container

The item the wrap moves is never rebuilt, so the level rule of the previous
section holds. A second press on the wrapped item is along the new root's
axis at an end, so it changes nothing.

<!-- doctrine:section sec-05 -->
## Sibling focus

`focus-next-sibling` and `focus-previous-sibling` step from the selected item
to its next or previous sibling, wrapping, focus a window in that sibling, and
select the sibling (DEC-162, DEC-165).

### The pure step

```lisp
;; src/model/tree.lisp
(defun tree-sibling (tree item direction)
  "The item DIRECTION (:next or :previous) of ITEM among its siblings in TREE,
wrapping; nil when ITEM is the root, absent, or an only child."
  ...)
```

```lisp
;; src/model/plan.lisp, beside active-child
(defun recent-window (item history)
  "The window HISTORY points at in ITEM: ITEM itself when it is a window;
otherwise the RECENT-WINDOW of its active child. Nil for an empty container."
  ...)
```

The descent uses the history of the seat that pressed the key, not the
plan's. The plan is evaluated with the primary seat's history
(`plan-inputs`), so descending through plan entries would send a second seat
to the primary seat's window. It also needs no plan, so an empty plan (no
area, or a failed evaluation) cannot yield a nil focus.

`active-window` in `src/model/chrome.lisp` is the same descent read out of a
plan's entries, whose active children were picked by `active-child` under the
plan's history. It becomes `recent-window` over `plan-history`, so there is
one descent. Its one caller, `tab-label`, passes containers of the plan, for
which the two agree. For a container the plan does not hold, the old form
answered nil and the new one answers a window; nothing reaches that case.

**Limits that exist today and stay.** A tabbed or overlay container shows
the primary seat's active child, so a second seat that focuses another tab,
by this command or by `focus-next`, holds a window that is not shown. And
while a switch is pending, a seat's focus is the switch candidate, so
`take-focus` does not move it; no key of the switcher keymap reaches this
command.

### The command

```lisp
(defun focus-sibling (direction)
  "Focus the DIRECTION sibling of the current seat's selected item and select
it. Nothing without a focus, at the root, or for an only child."
  ...)
```

In order:

1. `selected-item` gives the item to step from.
2. `tree-sibling` gives the sibling, or nil: stop.
3. The window to focus is `recent-window` of the sibling under the invoking
   seat's focus history in the cell (`seat-focus-history`): the sibling
   itself when it is a window, otherwise the descent through each
   container's `active-child`. Nil only for an empty container, which a
   normalised tree does not hold; with nil, stop.
4. `take-focus` on that window.
5. The seat's selection becomes `selection-of` the sibling for that window,
   made *after* the focus change, because focusing replaces the stored history
   a selection is tied to.

A container sibling is outlined whatever the step started from. A window
sibling gives a level-0 selection, which draws no outline. The ring walked is
therefore the same from every start:

| Tree | Start | Presses of `focus-next-sibling` |
|---|---|---|
| `share-h [a, T [b c], d]` | `a`, no selection | `T` outlined (focus on `T`'s active window) → `d` → `a` → `T` outlined |
| same | `b`, no selection | `c` → `b` (the ring is `T`'s children) |
| same | `T` outlined | `d` → `a` → `T` outlined |
| `share-h [a]` | `a` | nothing |
| any | root outlined | nothing |

Consequence, accepted in DEC-165: a plain sibling step can raise an outline,
and `move-*` then moves that container. `select-child` lowers it.

This is tree order only. Directional focus between containers at the
selection's level is IDE-008.

<!-- doctrine:section sec-07 -->
## Verification

Decisions are tested as pure functions; a command gets one test where its
wiring is the thing at risk. No test reads a shipped default (STD-001): a test
that presses a key binds that key itself, and trees are built by the fixture
helpers in `t/fixtures/` (STD-003). Tests state behaviour (STD-002).

### `t/tree.lisp`

- swap moves an end item to the other end and keeps the others' order
- repeated swap-next returns a three-child container to its first order after three presses
- swap carries weights with the children
- promote and demote: the three rows of the table in § Ordering edits, each
- rotate next then previous is the identity; three rotations of three children is the identity
- mirror twice is the identity; mirror carries weights
- equalise makes the plan's extents equal in a `share-h`; it does not change a child container's own children
- each of swap, promote, demote, rotate, mirror on a one-child container, and equalise on an equal container, returns the same tree (`eq`)
- swap, promote and demote given a container move that container among its siblings and leave every leaf and weight inside it intact
- `tree-sibling` wraps both ways; nil for the root, an absent item and an only child

### `t/direction.lisp`

- one test per row of the wrap table in § A move with no place
- the wrap applies to a container item as to a window
- the wrapped item has weight 1 whatever its weight was
- the three rows of the table in § No hoist, and no round trip
- every existing row for a move that has a place stays as it is, including the rows that leave a one-container root

### `t/plan.lisp`

- `recent-window` of a window is the window; of a container, the most recently focused window inside it at any depth; the first window without history; nil for an empty container
- chrome's tab labels are unchanged: `active-window` has no test of its own and one caller, `tab-label`, whose bar tests stay as they are

### `t/selection.lisp`

- `selected-item` is the outlined container at level ≥ 1, the focus at level 0, nil without a focus
- `move-through-selection` keeps the level when the move collapses the old parent, when it enters a sibling container, and through the root wrap: the outlined container has the same id before and after two consecutive moves
- a selection that no longer applies is not revived by a move
- `selection-of` a container gives a selection whose outlined container is that container; of the window, level 0

### `t/commands.lisp`

- with a container outlined, `move-right` moves the container and the outline stays on it across two presses
- root outlined: movement and sibling focus leave the tree `eq` and the root still outlined; a shaping command reaches the root
- no focus: movement and sibling focus change nothing; a shaping command reaches the root
- from a second seat, sibling focus into a container picks that seat's most recent window there, not the primary seat's
- sibling focus walks `share-h [a, T [b c], d]` as `a → T → d → a` and back, with `T` outlined on arrival
- `demote`, through the command, moves the selected item
- sibling focus on an only child changes neither focus nor selection
- `shape-mode`, entered by a key the test binds, reaches each shaping command and each of the selection and sibling keys it binds

Not tested here: stickiness, eating, cancel keys and the absence of
fall-through to the root keymap. Those are properties of every keymap and
`t/mode.lisp` and `t/modes-headless.lisp` own them. The four shipped root
bindings are defaults; the perturbation run covers them and no test pins
them (STD-001).

### Existing tests that change

These pin behaviour this slice changes on purpose. Each is rewritten to the
new behaviour, not deleted.

| Test | Pins today | Becomes |
|---|---|---|
| `t/tree.lisp` `tree-swap-does-not-wrap`, `a-boundary-swap-returns-its-input`, the end-of-container assertion in `tree-swap-acts-within-the-nested-container-holding-the-window`, and the end-of-container `eq` assertions in the two `tree-swap-reorders-…` tests | a swap at an end changes nothing | the wrap rows of § Ordering edits |
| `t/commands.lisp` `swap-stops-at-the-end-of-the-container` | the same, through the commands | swap wraps |
| `t/direction.lisp` `*worked-moves*` rows "across the axis, no ancestor" and "first in the order, the row has no place above" | `:unchanged` | the wrapped trees |
| `t/commands.lisp` `move-with-no-room-leaves-the-tree-alone` | no room: tree unchanged | only the along-the-axis presses stay unchanged |
| `t/commands.lisp` `a-window-edit-voids-the-selection` | `swap-next` voids a raised selection | `swap-next` moves the outlined container and keeps the selection; a window edit that still voids (`grow-*`) keeps the old claim |
| `t/layers.lisp` `*facade-exports*` | the exact set of exported names | gains the new commands and `shape-mode` |

### Gates

`just lint` with zero warnings (POL-001), `just test`, `just integration`,
`just style-independence`, and the default-perturbation run green with the new
`shape-mode` row (POL-002).

### Requirement

REQ-014 gains six appended criteria through a revision at reconcile; none is
renumbered and REQ-025 is unchanged:

1. With a container outlined, move, swap, promote and demote act on that container, and the outline stays on it.
2. A move with no place in any container puts the item beside the whole arrangement on that side.
3. A swap at the end of a container moves the item to the other end.
4. Demote moves an item to last place; the last item exchanges with the one before it.
5. Focus steps to the next or previous sibling of the selected item, wrapping, and selects that sibling.
6. A container's children can be rotated either way, reversed, and given equal weights.

<!-- doctrine:section sec-08 -->
## Code impact

| Path | Change |
|---|---|
| `src/model/tree.lisp` | `swap-position` answers `:first` / `:last` at the ends; `end-position`, `tree-demote`; `tree-promote` over `end-position`; `container-rotated`, `container-mirrored`, `container-equalised`; `tree-sibling`; `fresh-child` returns its argument at weight 1; `reorder-window` loses its nil branch; docstrings that say "window" where an item is meant |
| `src/model/direction.lisp` | `wrap-root`; `tree-move` gains the third branch; its docstring |
| `src/model/plan.lisp`, `src/model/chrome.lisp` | `recent-window`; `active-window` over it |
| `src/model/selection.lisp` | `selected-item`, `move-through-selection`, `selection-of`; header comment names the two level policies |
| `src/commands/commands.lisp` | `edit-through-seat-selection`, `edit-selected-item`; `edit-selected-container` over the former; `move`, `swap-next`, `swap-previous`, `promote` through `edit-selected-item`; new commands `demote`, `rotate-next`, `rotate-previous`, `mirror`, `equalise`, `focus-next-sibling`, `focus-previous-sibling`; `shape-mode`; root keymap entries |
| `src/packages.lisp` | exports for the new model functions and commands |
| `t/tree.lisp`, `t/direction.lisp`, `t/commands.lisp`, `t/selection.lisp`, `t/plan.lisp` | as § Verification, including the table of existing tests that change |
| `t/layers.lisp` | `*facade-exports*` gains the new names |
| `t/fixtures/` | a helper only if two suites need the same tree or selection set-up |
| `README.md` | root key table; a `shape-mode` table; the swap and move descriptions |
| `scripts/perturb-defaults.lisp` | a `shape-mode` row in `*keymaps*` |

Not touched: the plan struct and its evaluator, chrome's drawing, the
protocol appliers, `normalise`, `edit-through-selection`, `move-edge`,
`group`.

**Coupling.** `commands.lisp` gains no knowledge of the selection struct: it
calls three functions of `selection.lisp` and passes their values on.
`direction.lisp` gains no dependency: `side-rule` and `side-ordered` are in
`side.lisp`. Sibling focus reads no plan.

**Follow-ups at close.** IMP-079 done. IMP-076 narrowed to its
directional-swap half. A chore for the missing `split-mode` and `group-mode`
perturbation rows. IDE-010 keeps the wider question of automatic collapse,
now including the one-child wrapper root (DEC-174).

<!-- doctrine:section sec-06 -->
## Commands and keys

### Commands

All are nullary `defcommand`s in `src/commands/commands.lisp`, so a key can
bind them (REQ-004).

| Command | Body | Status |
|---|---|---|
| `move-left` … `move-down` | `edit-selected-item #'tree-move side …` | changed subject |
| `swap-next`, `swap-previous` | `edit-selected-item #'tree-swap direction` | changed subject; now wraps |
| `promote` | `edit-selected-item #'tree-promote` | changed subject |
| `demote` | `edit-selected-item #'tree-demote` | new |
| `rotate-next`, `rotate-previous` | `edit-selected-container` over `container-rotated` | new |
| `mirror` | `edit-selected-container #'container-mirrored` | new |
| `equalise` | `edit-selected-container #'container-equalised` | new |
| `focus-next-sibling`, `focus-previous-sibling` | `focus-sibling direction` | new |

The docstrings of the changed commands say "the selected item" and describe
the wrap; `swap-next` no longer says "without wrapping".

### Root keymap (DEC-163)

| Key | Command |
|---|---|
| `Super+period` | `focus-next-sibling` |
| `Super+comma` | `focus-previous-sibling` |
| `Super+Ctrl+Return` | `demote` |
| `Super+o` | `shape-mode` |

All four are free in the shipped keymap, and clear of SL-012's pointer
bindings and `Super+Shift+Tab`, and of SL-013's planned `Super+f` and
`Super+m`.

### `shape-mode` (DEC-163, DEC-166, DEC-168)

```lisp
(defkeymap (shape-mode :exit :sticky)
  ("space" leave-keymap)
  ("Right" rotate-next)
  ("Down" rotate-next)
  ("Left" rotate-previous)
  ("Up" rotate-previous)
  ;; Super still held from the prefix
  ("Super+Right" rotate-next)
  ("Super+Down" rotate-next)
  ("Super+Left" rotate-previous)
  ("Super+Up" rotate-previous)
  ("m" mirror)
  ("e" equalise)
  ;; a mode's keys are not looked up in the root keymap
  ("Super+i" select-parent)
  ("Super+Shift+i" select-child)
  ("Super+period" focus-next-sibling)
  ("Super+comma" focus-previous-sibling))
```

The mode is sticky and eats unbound keys, the `defkeymap` default. In a mode,
keys are looked up in the mode's keymap only (`seat-active-keymap`), so the
four selection and sibling keys are bound here as well as at the root; that
lets the user retarget the selection without leaving. `space` and the
injected cancel keys leave. Eating means stray typing does nothing.

`space`, `m` and `e` are bound bare, as `space` is in `split-mode`,
`group-mode` and `resize-mode`: they answer once Super is released. Only the
arrows repeat under Super, because rotating is what the user does with the
prefix still held.

The repeated bindings are the same workaround `resize-mode` uses. Keymap
layers that fall through to the root would remove both; that is outside this
slice.

