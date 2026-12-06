<!-- doctrine:section sec-01 -->
## Overview

This slice gives the seat selection its structural verbs and adds the missing
ordering edits. A user can select a pane and move it, walk between sibling
panes, and reorder or even out one container's children.

**Current behaviour.** `select-parent` raises a selection and chrome outlines
it, but only `set-rule` and `cycle-rule` act on it. `move-*`, `swap-next`,
`swap-previous`, `promote`, `grow-*` and `shrink-*` always take the focused
window
(`edit-focused-window`, `src/commands/commands.lisp`). A swap stops at its
container's ends. A move with no place anywhere does nothing. There is no
rotate, mirror, equalise, demote or sibling focus.

**Target behaviour.**

| Family | Commands | Acts on |
|---|---|---|
| Movement | `move-*`, `swap-next`, `swap-previous`, `promote`, `demote`, `grow-*`, `shrink-*` | the selected item: the outlined container, else the focused window (DEC-158, DEC-177) |
| Sibling focus | `focus-next-sibling`, `focus-previous-sibling` | steps from the selected item to its sibling and selects it (DEC-162, DEC-165) |
| Shaping | `rotate-next`, `rotate-previous`, `mirror`, `equalise` | the selection's container, as `set-rule` does (DEC-073, DEC-161, DEC-166) |

Two edits change for every caller: a sibling swap wraps (DEC-160), and a move
with no place in a `share-h` or `share-v` root wraps the whole arrangement
across that side (DEC-175). The root is never replaced by one of its children
(DEC-174).

**Boundary.** Everything is a pure edit in `src/model/` plus thin commands
(ADR-003); edits return a new tree, or the same tree by identity when nothing
changes (ADR-004). The tree edits already accept a container as the item they
move (`tree-window` excludes only nil and `:root`), so container movement
needs no new tree edit: the work is in choosing the item and keeping the
selection. No protocol or chrome code changes; the plan code gains only
`recent-window`. The selection struct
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

### Two ways to keep a selection

A selection stores a window and a level: how many containers above the window
it stands for. Two kinds of edit act through it, and they keep it differently
because they do different things to the item they act on.

```mermaid
flowchart TD
  K[key press] --> C{command family}
  C -->|shaping, set-rule, cycle-rule| EC[edit-selected-container]
  C -->|movement, resize| EI[edit-selected-item]
  EC --> ETS[edit-through-selection<br/>target: the selection's container<br/>level lowered by lineage shortening]
  EI --> SI[selected-item, then the tree edit,<br/>then selection-of the same item]
  ETS --> S[edit-through-seat-selection<br/>store tree in cell, re-stamp selection]
  SI --> S
```

The diagram shows the one shared store step and the two ways above it.
`edit-through-selection` exists (DEC-073); the rest is new.

| | Container edits (`edit-through-selection`, exists) | Item edits (new) |
|---|---|---|
| Target at level 0 | the container holding the focused window | the focused window |
| Target at level n ≥ 1 | the container at level n | the same container |
| Edit function | container → container | (tree, item) → tree |
| Selection afterwards | the stored level, lowered by the levels the edit removed from the focus's lineage | `selection-of` the item in the new tree: the selection that stands for the same item (DEC-176) |
| Why | a rule edit can collapse the target itself | a move or resize keeps the item it acts on |

**Why the item can be found again (DEC-176).** `take-step`,
`enter-container`, `climb-beside`, the root wrap and the edge moves place the
item, unchanged, in a new or rebuilt child; none rebuilds the item or anything
inside it. `normalise` returns a container it does not change by identity
(`replace-children`), so the moved item is in the new tree as the same
object, and `selection-of` finds it on the focus's lineage. Should a move ever
hand `normalise` a tree in which it rebuilds the moved item, `selection-of`
answers nil: the outline drops rather than landing on another container.

**A void selection stays void.** `selected-item` resolves the stored
selection first (`selection-level`); one that no longer applies resolves to
level 0, so the item is the focused window, and `selection-of` the focused
window is a level-0 selection, which draws no outline. No separate rule is
needed.

### `src/model/selection.lisp`

```lisp
(defun selected-item (selection tree focus history)
  "The item SELECTION stands for in TREE: the outlined container, else FOCUS
(nil without one)."
  (or (outlined-container selection tree focus history) focus))

(defun selection-of (item tree window history)
  "The selection that stands for ITEM, WINDOW or a container holding it, in
TREE under HISTORY: WINDOW at ITEM's place on its lineage. Nil when ITEM is
not on WINDOW's lineage."
  ...)
```

The header comment names the two ways a selection is kept.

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
seat's selected item, and keep the selection on ITEM (DEC-158, DEC-176).
Nothing without a selected item."
  ...)
```

`edit-through-seat-selection` is today's `edit-selected-container` body with
the call to `edit-through-selection` lifted out as the `edit` argument. It is
the only place that pairs `edit-tree` with `selection-in-tree`.
`edit-selected-item`'s `edit` is `selected-item`, the tree edit, then
`selection-of` that item in the new tree; it holds no decision of its own.

Callers after the change:

| Entry point | Commands |
|---|---|
| `edit-selected-item` | `move-*`, `swap-next`, `swap-previous`, `promote`, `demote`, `grow-*`, `shrink-*` (DEC-177) |
| `edit-selected-container` | `set-rule`, `cycle-rule`, `rotate-next`, `rotate-previous`, `mirror`, `equalise` |
| `edit-focused-window` (unchanged; window-addressed, the selection does not apply) | `group-*`, `swap-last` (SL-012), `toggle-zoom` (SL-013) |

### Boundary cases

| State | Movement and resize | Shaping |
|---|---|---|
| No selection, or level 0 | acts on the focused window, as today | acts on the window's container |
| Container outlined | acts on that container; outline stays on it | acts on that container |
| Root outlined | same tree (`eq`); selection still stands | acts on the root |
| No focus | nothing | acts on the root |
| No seat | nothing | acts on the root |

The root cases need no code: `tree-move`, `tree-swap`, `tree-to-end` and
`tree-move-edge` already return the input tree for an item with no holder.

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

`swap-position` (internal to the model) now never answers nil, so its
docstring changes, and the "unchanged when it gives nil" branch of `reorder-window`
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

(defun tree-to-end (tree item end)
  "TREE with ITEM moved to END (:first or :last) of its container, or, already
there, exchanged with the one child beside it (END-POSITION)."
  ...)
```

`tree-to-end` replaces `tree-promote`: `promote` passes `:first` and `demote`
`:last`, so there is one edit, not two mirrored ones.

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
`share-v`; it does not put a master on the right (that is IMP-080). In `master-stack`, `equalise`
evens out the stack; the master's width is the rule's `:ratio`, which ignores
the master's weight, so it does not change.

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
  C -->|no| D{the root's rule has an axis,<br/>side across it, and another<br/>window remains without the item?}
  D -->|yes| W[wrap-root: DEC-175]
  D -->|no| U[return tree, eq]
  S --> N[normalise]
  CB --> N
  W --> N
```

The first two branches exist and are unchanged. The third is new. A move that
has a place today gives the same tree as today.

### The wrap (DEC-175)

```lisp
(defun wrap-root (lineage child side)
  "The root of LINEAGE, (P . above), with CHILD, a member of P, taken out and
its item placed beside the whole arrangement on SIDE: a new root of SIDE's
side-rule holding the old root and the item, both at weight 1, the item first
for :left and :top. P is the root or any container below it. Nil when the
root's rule has no axis, when SIDE runs along it, or when the old root without
the item holds no window. Not normalised."
  ...)
```

It reuses `vacate` (the old root without the item), `side-rule` and
`side-ordered`. "Across the root's axis" is a non-nil `(rule-axis root-rule)`
for which `(axis-step axis side)` is nil; a rule with no axis (`master-stack`,
`tabbed`, `overlay`) never wraps. "Another window remains" is `tree-windows`
of the vacated root being non-empty: it excludes only a press whose wrap would
change the tree but not what is on screen, as in `share-h [overlay [b]]`,
where the wrap would destroy the overlay and replace the root rule. The
new root has no id until the cell stamps it; the old root keeps its id as a
child, and loses it only if `normalise` collapses it (DEC-087).

Rows by root rule. `ms` is `master-stack`.

| Root | Item, side | Result | Note |
|---|---|---|---|
| `share-h [a b c d]` | `b`, down | `share-v [share-h [a c d], b]` | the decided example |
| `share-h [a b c d]` | `a`, left | unchanged | along the root's axis, at the end |
| `share-h [a b]` | `b`, up | `share-v [b, a]` | the old root collapses |
| `share-h [a, share-v [b c]]` | `c`, down | `share-v [share-h [a b], c]` | deep item; inner container collapses |
| `share-h [tabbed [a b c]]` | `c`, down | `share-v [tabbed [a b], c]` | a deep item in a root with one child wraps; the old root collapses |
| `share-h [a b c]` | `b` down, then `c` down | `share-v [share-h [a c], b]`, then `share-v [a c b]` | two presses: the first wrap makes the `share-v` the second climbs into; the old root collapses |
| `share-h [overlay [b]]` | `b`, down | unchanged | no other window remains |
| `share-h [a]` | `a`, any side | unchanged | the only window |
| `ms [m s1 s2]` | `m` left, `s1` up, `s2` right | unchanged | no axis: never wraps |
| `ms [m s1 s2]` | `m`, right | as today: `m` exchanges with a stack child | the step handler answers |
| `tabbed [a b c]` | `b`, left or up | `tabbed [b a c]` | a rule with no axis steps by order |
| `tabbed [a b c]` | `a`, left | unchanged | first tab has no step; no axis, no wrap |

The item takes weight 1 in the new root, as an item entering a container
does. Its old weight is not kept.

`master-stack` is the shipped root rule and has no axis, so in the default
layout a move with no place still does nothing. Successive moves cannot take a
master-stack root apart, which they would if it wrapped: `ms [m s1 s2]`, `s1`
up, would give `share-v [s1, ms [m s2]]`, and `s2` up would then climb into
the new root and leave `share-v [s1 s2 m]`. To get the wrap, the user first
gives the root an axis rule (`cycle-root-rule`). `overlay` behaves as
`tabbed`.

### No hoist, and no round trip (DEC-174)

`tree-move` never replaces the root with one of its children, and `normalise`
still never collapses the root. Two consequences follow, and both are
accepted.

**Moving the item back is an ordinary move.** It enters the old arrangement
through that container's entry handler, at weight 1, so it need not land
where it started:

| Start | Presses | Result |
|---|---|---|
| `share-h [a b]` | `b` up, `b` down | `share-v [a b]`: the root's rule is now `share-v` |

**A one-child wrapper root can remain** when the item moved back enters the
old root, which is then the root's only child; `cycle-root-rule` then cycles
the wrapper. This state already exists today:
a window that enters the root's only other child leaves it
(`share-h [a, T [b c]]`, `a` right, gives `share-h [T [a b c]]`, which
`t/direction.lisp` pins). Removing it belongs with the wider question of
automatic collapse, IDE-010.

### With an outlined container

The item the wrap moves is never rebuilt, so `selection-of` finds it in the
new tree and the outline stays on it (§ The selected item). A second press on the wrapped item is along the new root's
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

`neighbour` with `:wrap` answers the item itself for a one-element list, so
`tree-sibling` tests for an only child before asking it.

```lisp
;; src/model/plan.lisp, beside active-child
(defun recent-window (item history)
  "The window HISTORY points at in ITEM: ITEM itself when it is a window;
otherwise the most recent window of HISTORY inside ITEM, else ITEM's first
window. Nil for an empty container."
  ...)
```

This is the window reached by following `active-child` down from ITEM, stated
directly: at each level `active-child` picks the child holding the most recent
window of HISTORY among ITEM's windows, else the first child.

```lisp
;; src/model/selection.lisp
(defun sibling-step (selection tree focus history windows direction)
  "The DIRECTION sibling of the item SELECTION stands for in TREE, and the
window to focus in it: (values sibling window). SELECTION applies under FOCUS
and HISTORY, the seat's stored history; WINDOWS, the windows the seat has
focused in the cell, most recent first, pick the window. Nil when there is no
selected item, it is the root or an only child, or the sibling holds no
window."
  ...)
```

`sibling-step` is `selected-item`, then `tree-sibling`, then `recent-window`.
It holds every decision of the command; the command only acts on its answer.
It takes two histories because they answer different questions: a selection
applies only under the stored history it was made with, compared by identity
(`seat-stored-history`, DEC-083), while `recent-window` needs the seat's
windows in this cell (`seat-focus-history`), a list built afresh on each
read.

The descent uses the history of the seat that pressed the key, not the
plan's. The plan is evaluated with the primary seat's history
(`plan-inputs`), so descending through plan entries would send a second seat
to the primary seat's window. It also needs no plan, so an empty plan (no
area, or a failed evaluation) cannot yield a nil focus.

`active-window` in `src/model/chrome.lisp` stays as it is. It answers a
different question: the window a tab shows, read from the plan's entries. A
cell can hold a tree that is not normalised (`make-cell` and `edit-tree` stamp
but do not normalise), and there the two differ: in `tabbed [overlay
[overlay [], b], c]` with no history the outer overlay shows its empty child,
so its tab label is empty, while `recent-window` answers `b`. The label must
name what is shown.

**Limits that exist today and stay.** A tabbed or overlay container shows
the primary seat's active child, so a second seat that focuses another tab,
by this command or by `focus-next`, holds a window that is not shown. While a
switch is pending, a seat's focus is the switch candidate; see the command's
first step. Only
the primary seat's outline is drawn (`wm-desired-chrome`), so on a second seat
a sibling step changes what `move-*` moves with nothing on screen to show it.

### The command

```lisp
(defun focus-sibling (direction)
  "Focus the DIRECTION sibling of the current seat's selected item and select
it. Nothing without a focus, at the root, or for an only child."
  ...)
```

In order:

0. When a switch is pending (`seat-switch`), it is discarded without
   committing it (`leave-mode`), as `click-focus` does (DEC-132): a sibling
   step is a focus choice of its own. With no switch pending nothing is left,
   so a step made inside `shape-mode` stays in the mode. No key of the
   switcher keymap reaches this command, but the control socket calls any
   command without a keymap (`src/session/control.lisp`), so the command
   cannot assume no switch is pending. Without this step `take-focus` would
   write the stored history while the candidate kept the effective focus, and
   the new selection would not apply.
1. `sibling-step` with the seat's selection, the cell's tree, the seat's
   focus, its stored history (`seat-stored-history`) and its windows in the
   cell (`seat-focus-history`) gives the sibling and the window; nil: stop.
2. `take-focus` on that window.
3. The seat's selection becomes `selection-of` the sibling for that window
   under the seat's stored history, read *after* the focus change, because
   focusing replaces the stored history a selection is tied to.

A container sibling is outlined whatever the step started from. A window
sibling gives a level-0 selection, which draws no outline. The ring walked is
therefore the same from every start:

| Tree | Start | Presses of `focus-next-sibling` |
|---|---|---|
| `share-h [a, T [b c], d]` | `a`, no selection | `T` outlined (focus on `T`'s recent window) → `d` → `a` → `T` outlined |
| same | `b`, no selection | `c` → `b` (the ring is `T`'s children) |
| same | `T` outlined | `d` → `a` → `T` outlined |
| `share-h [a]` | `a` | nothing |
| any | root outlined | nothing |

Consequence, accepted in DEC-165: a plain sibling step can raise an outline,
and `move-*` then moves that container. `select-child` lowers it one level a
press, and the focused window can be several levels inside the sibling, so
reaching it can take several presses.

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
- `tree-to-end` to `:first` and to `:last`: the three rows of the promote and demote table in § Ordering edits, each
- one press on `[a b c]` with weights 1, 2, 3: `rotate-next` gives `[c a b]`, `rotate-previous` `[b c a]`, `mirror` `[c b a]`, each child keeping its own weight
- rotate next then previous is the identity; three rotations of three children is the identity; mirror twice is the identity
- equalise makes the plan's extents equal in a `share-h`; it does not change a child container's own children
- each of swap, promote, demote, rotate, mirror on a one-child container, and equalise on an equal container, returns the same tree (`eq`)
- swap, promote and demote given a container move that container among its siblings and leave every leaf and weight inside it intact
- `tree-sibling` wraps both ways; nil for the root, an absent item and an only child

### `t/direction.lisp`

- one test per row of the wrap table in § A move with no place
- the wrap applies to a container item as to a window
- the wrapped item has weight 1 whatever its weight was
- the row of the table in § No hoist, and no round trip
- every existing row for a move that has a place stays as it is, including the rows that leave a one-container root

### `t/plan.lisp`

- `recent-window` of a window is the window; of a container, the most recently focused window inside it at any depth; the first window without history; nil for an empty container

### `t/selection.lisp`

- `selected-item` is the outlined container at level ≥ 1, the focus at level 0, nil without a focus
- `selection-of` a container gives a selection whose outlined container is that container; of the window, level 0
- `selection-of` the moved container, after a move that collapses its old parent, one that enters a sibling container, and the root wrap, outlines that container (same id) across two consecutive moves
- a selection that no longer applies stays void through a move: the item is the focused window and the kept selection draws no outline
- `sibling-step` gives the sibling and its recent window under the windows it is given, for a window sibling and a container sibling; a raised selection steps from its container only under the stored history it was made with; nil at the root and for an only child

### `t/commands.lisp`

- with a container outlined, `move-right` moves the container and the outline stays on it across two presses
- with `T` outlined in `share-h [a, T [b c]]`, `move-down` wraps the root and the cell's stored tree outlines `T` by its id: the new root gets an id from stamping, and the selection still applies (RSK-011)
- with a container outlined, `grow-right` moves that container's right edge, not the focused window's, and the outline stays on it
- root outlined: movement and sibling focus leave the tree `eq` and the root still outlined; a shaping command reaches the root
- no focus: movement and sibling focus change nothing; a shaping command reaches the root
- from a second seat, sibling focus into a container picks that seat's most recent window there, not the primary seat's
- sibling focus walks `share-h [a, T [b c], d]` as `a → T → d → a` and back, with `T` outlined on arrival
- `demote`, through the command, moves the selected item
- `rotate-next`, through the command, rotates the outlined container's children and keeps the outline on it
- sibling focus on an only child changes neither the focus, the seat's focus history, nor the selection
- sibling focus called through the control socket while a switch is pending discards the switch, focuses the sibling's window and leaves it selected

Not tested here: the keymaps. Stickiness, eating, cancel keys and the absence
of fall-through to the root keymap are properties of every keymap, which
`t/mode.lisp` and `t/modes-headless.lisp` own. Which command each shipped key
calls is a default: no test pins it (STD-001), and the perturbation run, which
empties each shipped keymap, shows only that no test depends on it, not that
it is right. The shipped targets are checked at audit by an agent (VA): the
completed root keymap and `shape-mode` are read against the tables of
§ Commands and keys (DEC-163, DEC-166, DEC-168) and the README's key tables.

### Existing tests that change

These pin behaviour this slice changes on purpose. Each is rewritten to the
new behaviour, not deleted.

| Test | Pins today | Becomes |
|---|---|---|
| `t/tree.lisp` `tree-swap-does-not-wrap`, `a-boundary-swap-returns-its-input`, the end-of-container assertion in `tree-swap-acts-within-the-nested-container-holding-the-window`, and the end-of-container `eq` assertions in the two `tree-swap-reorders-…` tests | a swap at an end changes nothing | the wrap rows of § Ordering edits |
| `t/commands.lisp` `swap-stops-at-the-end-of-the-container` | the same, through the commands | swap wraps |
| `t/direction.lisp` `*worked-moves*` rows "across the axis, no ancestor" and "first in the order, the row has no place above" | `:unchanged` | the wrapped trees |
| `t/commands.lisp` `move-with-no-room-leaves-the-tree-alone` | no room: tree unchanged | only the along-the-axis presses stay unchanged |
| `t/commands.lisp` `a-window-edit-voids-the-selection` | `swap-next` voids a raised selection | `swap-next` moves the outlined container and keeps the selection; a window edit that still voids (`group-*`) keeps the old claim |
| `t/tree.lisp` tests that call `tree-promote` | promote by that name | call `tree-to-end` with `:first`; the trees they assert do not change |
| `t/layers.lisp` `*facade-exports*` | the exact set of exported names | gains the new commands and `shape-mode` |
| `t/properties.lisp`: the edit generator, `apply-edit` and `holder-edit-p` | generated `(:promote item)` edits call `tree-promote`, also in stamped edit sequences, and count as reorder edits for the holder-id property | a `(:to-end item end)` edit calling `tree-to-end`; the generator draws both ends; `holder-edit-p` names `:to-end` in place of `:promote` |

### Gates

`just lint` with zero warnings (POL-001), `just test`, `just integration`,
`just style-independence`, and the default-perturbation run green with the new
`shape-mode` row (POL-002).

### Requirement

REQ-014 gains seven appended criteria through a revision at reconcile; none
is renumbered and REQ-025 is unchanged:

1. With a container outlined, move, swap, promote and demote act on that container, and the outline stays on it.
2. A move with no place in any container, in a root whose rule has an axis (`share-h`, `share-v`), across that axis, puts the item beside the whole arrangement on that side when another window remains outside it; in every other case such a move leaves the tree unchanged.
3. A swap at the end of a container moves the item to the other end.
4. Demote moves an item to last place; the last item exchanges with the one before it.
5. Focus steps to the next or previous sibling of the selected item, wrapping, and selects that sibling.
6. A container's children can be rotated either way, reversed, and given equal weights.
7. With a container outlined, growing and shrinking move that container's edges, and the outline stays on it.

The same revision updates SPEC-002 (Arrangement engine, draft), whose
§ Tree edits says a swap stops at the ends and names `tree-promote`, and whose
§ Directional movement says a move with no destination returns the original
tree. Both become this design's behaviour (DEC-160, DEC-175).

<!-- doctrine:section sec-08 -->
## Code impact

| Path | Change |
|---|---|
| `src/model/tree.lisp` | `swap-position` answers `:first` / `:last` at the ends; `end-position`; `tree-to-end` replaces `tree-promote`; `container-rotated`, `container-mirrored`, `container-equalised`; `tree-sibling`; `fresh-child` returns its argument at weight 1; `reorder-window` loses its nil branch; docstrings that say "window" where an item is meant |
| `src/model/direction.lisp` | `wrap-root`; `tree-move` gains the third branch; its docstring |
| `src/model/resize.lisp` | `tree-move-edge`'s docstring and parameter name say item, not window; no change in behaviour |
| `src/model/plan.lisp` | `recent-window` |
| `src/model/selection.lisp` | `selected-item`, `selection-of`, `sibling-step`; header comment names the two ways a selection is kept |
| `src/commands/commands.lisp` | `edit-through-seat-selection`, `edit-selected-item`; `edit-selected-container` over the former; `move`, `swap-next`, `swap-previous`, `promote`, `move-edge` through `edit-selected-item`; new commands `demote`, `rotate-next`, `rotate-previous`, `mirror`, `equalise`, `focus-next-sibling`, `focus-previous-sibling`; `shape-mode`; root keymap entries; `*resize-step*`'s docstring names the selected item, not the focused window |
| `src/packages.lisp` | exports for the new model functions and commands |
| `t/tree.lisp`, `t/direction.lisp`, `t/commands.lisp`, `t/selection.lisp`, `t/plan.lisp` | as § Verification, including the table of existing tests that change |
| `t/layers.lisp` | `*facade-exports*` gains the new names |
| `t/properties.lisp` | the generated promote edit becomes a to-end edit over `tree-to-end`, in the generator, `apply-edit` and `holder-edit-p` |
| `t/fixtures/selections.lisp` (+ `orrery.asd`), `t/fixtures/wm.lisp` | `edit-keeping-selection` / `selections-through-edits`, the item-edit path; `selected-container` takes an optional seat (STD-003) |
| `README.md` | root key table; a `shape-mode` table; the swap and move descriptions |
| `scripts/perturb-defaults.lisp` | a `shape-mode` row in `*keymaps*` |

Not touched: the plan struct and its evaluator, `src/model/chrome.lisp`, the
protocol appliers, `normalise`, `edit-through-selection`, `group`.

**Coupling.** `commands.lisp` gains no knowledge of the selection struct: it
calls functions of `selection.lisp` and passes their values on.
`direction.lisp` gains no dependency: `side-rule` and `side-ordered` are in
`side.lisp`. Sibling focus reads no plan.

**Follow-ups at close.** IMP-079 done. IMP-076 narrowed to its
directional-swap half. A chore for the missing `split-mode` and `group-mode`
perturbation rows. IDE-010 keeps the wider question of automatic collapse,
now including the one-child wrapper root (DEC-174). A backlog item for a
keymap helper that binds an arrow block with and without Super, which
`resize-mode`, `shape-mode` and other keymaps repeat. A backlog item for the
other focus commands (`focus-next` and the like), which the control socket can
also call while a switch is pending; sibling focus settles it for itself
(§ Sibling focus).

<!-- doctrine:section sec-06 -->
## Commands and keys

### Commands

All are nullary `defcommand`s in `src/commands/commands.lisp`, so a key can
bind them (REQ-004).

| Command | Body | Status |
|---|---|---|
| `move-left` … `move-down` | `edit-selected-item #'tree-move side …` | changed subject |
| `grow-*`, `shrink-*` | `move-edge`, whose body becomes `edit-selected-item #'tree-move-edge edge delta` | changed subject (DEC-177) |
| `swap-next`, `swap-previous` | `edit-selected-item #'tree-swap direction` | changed subject; now wraps |
| `promote` | `edit-selected-item #'tree-to-end :first` | changed subject |
| `demote` | `edit-selected-item #'tree-to-end :last` | new |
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

The shaping keys act on the selection's container, as `set-rule` does. While
the user walks siblings here, that target moves: at a container sibling it is
the outlined sibling; at a window sibling (level 0, no outline) it is the
container whose children are being walked.

`space`, `m` and `e` are bound bare, as `space` is in `split-mode`,
`group-mode` and `resize-mode`: they answer once Super is released. Only the
arrows repeat under Super, because rotating is what the user does with the
prefix still held.

The repeated bindings are the same workaround `resize-mode` uses. Keymap
layers that fall through to the root would remove both; that is outside this
slice.

