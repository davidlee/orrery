<!-- doctrine:section sec-overview -->
## Overview

Nothing floats in orrery today. Every window a cell shows is a leaf of that
cell's layout tree, and its rectangle is whatever the tree's rules give it.
This slice adds floating windows: a window can be lifted out of the tree,
keeps a box of its own, and is drawn above the tiles. A key toggles it back.

It is the first of two slices for REQ-016 (floating windows). This one builds
the model, the plan and the toggle. Slice B (IMP-091) adds pointer and keyboard
move and resize, and makes dialogs float by default. Until slice B, a float can
be made, focused, zoomed and tiled again, but not moved.

### What changes

- **State.** A cell gains a *floating list* beside its tree. A window in a cell
  is in exactly one of the two. Each floating window has a *box*: a rectangle
  in fractions of the cell's layout area, remembered per window.
- **Plan.** The plan stays the one place anyone reads a window's rectangle
  (ADR-004). A new pure step, `show-floating`, runs after `evaluate` and adds
  one window entry per floating window, after the tiles.
- **Focus.** Tiles and floats are two *layers*. Directional focus and
  next/previous stay in the focused window's layer. A new command crosses.
- **Render.** Floats stack above tiles and tab bars, in order of focus
  recency. Each float casts a shadow.
- **Membership.** "The windows of a cell" now means tree windows and floating
  windows, through one function.

### The pipeline

The diagram shows where the new step sits. `evaluate` and the rule contract
(SPEC-002) are untouched; floating is merged in afterwards, as zoom already is.

```mermaid
flowchart LR
  tree[cell tree] --> evaluate
  inputs[area, history, style] --> evaluate
  evaluate -->|tiles| sf[show-floating]
  fl["floating-input cell: ((child . box) ...)"] --> sf
  sf -->|rule plan: tiles then floats| sz[show-zoom]
  sf -.->|read by| nav[directional focus]
  sz -->|shown plan| render[arrange, render, chrome, hit test]
```

Two plans exist, as before (DEC-137). The *rule plan* is what directional
focus reads; it now includes floats. The *shown plan* adds zoom and is what
render, chrome and the pointer read.

### Boundaries

In scope: REQ-016 criterion 1 (a toggle keeps the window in its context) and
criterion 4 (a float keeps a remembered box).

Out of scope, each held elsewhere:

| Not here | Held by |
|---|---|
| Pointer and keyboard move, resize, centre | slice B, IMP-091 |
| Dialogs floating by default; size from the client's hint | slice B, IMP-091 |
| Telling a float's client it is not tiled | slice B, IMP-091 (DEC-191) |
| A float that holds a container | IMP-093 (DEC-189 keeps it affordable) |
| `swap-last` involving a float | IMP-092 |
| One box per occurrence | IMP-094 (REQ-016 names it as the direction) |
| On-screen, clipped and off-screen classes | IMP-052, with scrolling (DEC-192) |
| A stored stacking order, keep-on-top, sticky windows, scratchpads | later; IDE-017, IDE-015 |

### One known departure

RFC-001 argues that an occurrence, a window in one cell, should own its size
and position. Here the box is per window: a window floating in two contexts
has the same box in both. REQ-016 accepts this for now and names per
occurrence as the direction. To keep that change small, every read and write
of a box names the cell as well as the window, though today's storage ignores
the cell.

### Size

The slice was split from a larger one, and this half is still large: six to
eight phases by estimate. The shadow is the part most easily cut if the plan
needs to shed work, since nothing else depends on it.

<!-- doctrine:section sec-state -->
## State: the floating list and the box

### The floating list

A cell holds its floating windows in a list beside its tree.

```lisp
(defstruct cell
  minter
  tree
  floating        ; new: a list of CHILD, in the order the windows were floated
  plan
  hint)
```

A *floating entry* is a `child`, the same struct the tree uses for a
membership (`src/model/tree.lisp:56`):

| Slot | In the tree | In the floating list |
|---|---|---|
| `item` | a window or a container | a window (a container later, IMP-093) |
| `weight` | the share of the parent | unused; always 1 |
| `marks` | the occurrence's zoom marks | the same |

Reusing `child` has two effects. Floating a window moves its `child` from the
tree to the list, so its marks travel with it and no copy step exists. And a
float that holds a container needs no change to this shape.

The list's order is the order in which the windows were floated; a newly
floated window goes last. Nothing reorders it. Stacking order is *not* stored
(see § Stacking); it is derived from focus history each time a plan is made.
The stored order exists so that `focus-next` and `focus-previous` have a
stable sequence to walk.

An example cell with two tiles and two floats, one of them maximised:

```lisp
tree      (container master-stack (child A) (child B))
floating  ((child C 1 (:maximized :on)) (child D))
```

### The box

A box is a `rect` (`src/model/geometry.lisp:3`) whose slots are fractions. The
unit is the *padded area*: the usable area inset by the style's padding, which
is the rectangle the root container is laid out in. So `(rect 0 0 1 1)` covers
exactly what a maximised window covers, and `(rect 1/4 1/4 1/2 1/2)` is the
centred half.

A box may reach outside `0..1`. Nothing clamps a stored box; the clamp is
applied each time the box is placed (see § The plan).

The box is stored per window, in a new slot of the window struct:

```lisp
(defstruct window
  ...
  (floating-box nil))   ; a rect of fractions, or nil until it first floats
```

It is set when the window first floats, kept while the window is tiled, and
gone when the window is. This refines DEC-100: the window struct may hold
state orrery owns for the window as a whole, not only what river reports.

All access goes through one pair in the WM layer:

```lisp
(floating-box cell window)          ; → rect or nil
(setf (floating-box cell window) box)
```

Both take the cell and ignore it. They are the only code that names the slot.
When boxes become per occurrence (IMP-094), these two bodies change and their
callers do not.

The pure layer never sees a window struct's slots. Where it needs boxes, the
WM layer hands it each floating entry paired with its box:

```lisp
(floating-input cell)   ; → ((child . box) ...), in the list's stored order
```

This one value is what `show-floating` consumes and what the plan records
(see § The plan).

### Where each fact lives

```mermaid
flowchart TB
  subgraph cell["cell (one per context × output)"]
    tree["tree: child → window | container"]
    fl["floating: child → window"]
  end
  subgraph window["window (one per river window)"]
    box["floating-box: rect of fractions"]
  end
  subgraph seat
    hist["history: (cell . window), most recent first"]
  end
  fl -->|names| window
  tree -->|names| window
  hist -->|orders floats for stacking| fl
```

| Fact | Scope | Home |
|---|---|---|
| Whether a window floats | per occurrence | which of the cell's two collections holds its `child` |
| Zoom marks | per occurrence | the `child`, in either collection |
| The box | per window | the window's `floating-box` slot |
| Stacking among floats | derived | the seat's focus history, filtered to the cell |
| Which layer is active | derived | the layer of the cell's focused window |

### Invariants

1. **One occurrence per cell.** A window is in a cell at most once: as a leaf
   of its tree or as an entry of its floating list, never both, never twice.
   Every writer below preserves this. Hot-plug merging of cells (IMP-004)
   will rely on it.
2. **A floating entry's item is a window.** No code path in this slice makes
   or handles a container item.
3. **A floating window has a box.** Every writer that adds a floating entry
   requires the window to have a box already. The toggle sets one first when
   the window has none, and does nothing when it cannot (see § The toggle).
   `show-floating` may therefore treat a missing box as a caller's error.
4. **History follows membership.** Every focus-history entry's window is a
   member of its cell: a tree window or a floating window. This widens
   DEC-095's wording from "a leaf of its cell's tree".

### Writers

The cell's header comment lists its writers by design; the floating list
gets the same treatment. `edit-tree` stays the only writer of the tree.

| Writer | Writes | Used by |
|---|---|---|
| `edit-floating (cell function)` | the floating list, to `(funcall function list)` | the two below, and mark edits on a float |
| `float-window (cell window)` | tree and list: moves the `child` out of the tree, weight reset to 1, to the end of the list | the toggle |
| `unfloat-window (cell window tree-position)` | list and tree: removes the entry, inserts the window at the position, restores its marks | the toggle |
| `add-floating (cell child)` | the list: appends the entry | a move from another context that carries a float |
| `cell-remove-windows` (existing) | each collection, only where it holds one of the windows | detach, reap |

`add-floating` is the one way a float enters a cell without having been a tile
there. `move-to-context` uses it when the window floats in the source and the
destination does not hold it: the destination gets a fresh `child` with the
source's marks, at the end of its list (see § Membership). The box needs no
carrying, since it is per window.

`cell-remove-windows` must not touch a collection that holds none of the
windows. `tree-remove-windows` normalises the tree even when it removes
nothing, and normalising can collapse a nested container with one child. So
removing a float must leave the tree as it is, the same object. The decision
is pure:

```lisp
(without-windows tree floating windows)
  ;; → (values tree* floating*): each without WINDOWS, the tree normalised
  ;;   once. A collection that holds none of WINDOWS comes back EQ.
```

`cell-remove-windows` writes each collection only when it changed.

`float-window` and `unfloat-window` each make two writes. Both run on the WM
thread within one command (ADR-002), so no reader sees the state between them.

The decisions behind them are pure and live in the model layer, where they
are tested without a cell:

```lisp
(floated tree floating window)
  ;; → (values tree* floating*): WINDOW's child moved from TREE to the end of
  ;;   FLOATING. Both unchanged when WINDOW is not in TREE.
(unfloated tree floating window tree-position)
  ;; → (values tree* floating*): the entry removed, WINDOW inserted at
  ;;   TREE-POSITION carrying the entry's marks. Both unchanged when WINDOW
  ;;   has no entry.
(floating-windows floating)          ; → windows, in stored order
(floating-entry floating window)     ; → child or nil
(occurrence-marks tree floating window)   ; → marks, from either home
(with-occurrence-marks tree floating window function)
  ;; → (values tree* floating*): the marks replaced by (funcall function marks)
  ;;   wherever the occurrence lives.
```

`floated` builds on `tree-child`, `fresh-child` and `tree-remove-windows`,
which exist. `unfloated` builds on `tree-insert` and `tree-set-marks`.

### Tests this section owes

Pure, on trees and lists written as literals:

- floating a tiled window moves it to the end of the floating list, with its
  marks, and removes it from the tree
- floating a window that is not in the tree changes nothing
- unfloating puts the window at the given position with the marks it had
  while floating
- a window floated and unfloated is in the cell exactly once at each step
- floating the last window of a nested container leaves a normalised tree
- marks read and written through `occurrence-marks` are the same whether the
  window is tiled or floating
- `without-windows` given only a float answers the same tree object, for a
  tree holding a nested container with one child; given only a tile, the same
  floating list

Through a cell: `cell-remove-windows` drops a floating window's entry and
leaves the tree unedited;
`add-floating` appends an entry with its marks; and a box set through
`(setf floating-box)` is read back for the same window in another cell.

<!-- doctrine:section sec-plan -->
## The plan

### Current and target

Today a plan is made in two pure steps: `evaluate` lays the tree out, and
`show-zoom` applies the active window's zoom. This section adds a step between
them and changes three things the plan records.

| | Today | Target |
|---|---|---|
| Steps | `evaluate` → `show-zoom` | `evaluate` → `show-floating` → `show-zoom` |
| Window entries | one per tree window, tree order | tiles in tree order, then floats bottom to top |
| The tree a plan came from | read off the first container entry; nil for an empty tree | a `tree` slot |
| The padded area | read off the root container entry's rect; absent for an empty tree | `(padded-area area style)`, always available |
| Floating input | none | a `floating` slot |

The second and third rows fix a gap that floating exposes. Once a cell's only
window floats, its tree is empty and `evaluate` emits no container entry.
Maximising that float, and judging whether the plan is current, must not
depend on an entry that is not there.

### What the plan records

```lisp
(defstruct plan
  windows      ; ((window . placement) ...): tiles, then floats bottom to top
  containers
  tree         ; new: the tree EVALUATE was given
  floating     ; new: ((child . box) ...), the input SHOW-FLOATING was given
  style area history zoom)
```

- `plan-tree` becomes the slot's reader. Its callers do not change.
- `plan-with` names the two new slots, as its docstring requires.
- `plan-current-p` gains the floating input and compares it entry by entry:
  the same `child` (`eq`) with an equal box (`equalp`). A changed mark makes a
  new `child`, and a changed box fails the box comparison, so either makes the
  plan stale. Slice B's drags depend on the second.

```lisp
(plan-current-p plan tree floating area history style)
```

### The padded area

```lisp
(padded-area area style)   ; → AREA inset by STYLE's padding; exact, unrounded
```

`evaluate` lays the root out in this rect today, inline. It becomes a named
function with three callers: `evaluate`, `show-floating`, and `show-zoom` for
the maximised placement. The leaf step rounds its input, so passing the
unrounded rect to `zoom-placement` gives the same pixels the root entry's
rounded rect gives now.

### Placing an item

`evaluate`'s inner loop decides, for each child, between recursing into a
container and placing a window. That decision becomes a function, so a
floating entry is placed by the same code a tile is:

```lisp
(item-entries item rect visible-p history style)
  ;; → (values window-entries container-entries)
  ;; A window: one entry, RECT through the leaf step.
  ;; A container: its entry and its children's, as EVALUATE's visit does now.
```

`evaluate` becomes `item-entries` on the root in the padded area, plus the
plan's bookkeeping. In this slice `show-floating` only ever passes a window.
The container branch is reached through `evaluate` alone, and no test here
floats a container (DEC-189, IMP-093).

### From a box to a placement

```lisp
(floating-tile box area style)   ; → an integer rect: where the float's tile lies
```

It works in four steps. The numbers follow a 1920×1080 output with a 30 px
bar, padding 4, gap 8 and 3 px of reserved rings.

| Step | Function | Example |
|---|---|---|
| 1. Padded area | `padded-area` | usable `(0 30 1920 1050)` → `(4 34 1912 1042)` |
| 2. Scale the box | `scale-rect` (new, geometry) | box `(1/4 1/4 1/2 1/2)` → `(482 589/2 956 521)` |
| 3. Round | `round-rect` | → `(482 294 956 522)` |
| 4. Clamp | `clamp-offset` (new, geometry) | inside the area already → offset `(0 0)` |

The tile then goes through `item-entries`, whose leaf step insets it by the
gap share and ring width, as for any tile: `(489 301 942 508)`. A float
therefore has the same gap and rings as a tile.

The box `(0 0 1 1)` gives exactly the maximised placement whenever the clamp
leaves the tile where it is. That holds for any style whose padded area keeps
the margin inside the usable area, which every non-negative padding does. A
style may set negative padding, though, and push the padded area out past the
usable area; the clamp then moves a full-size float back, and a maximised
window, which is not clamped, stays out. The two differ only in that case.

`scale-rect (fraction-rect onto)` maps a rect of fractions onto a rect:
`x = onto.x + fraction.x × onto.width`, and likewise for the rest. It is
exact; rounding is step 3's job.

### The clamp

A box may hang over the edge of the area. The clamp guarantees that part of
the window stays reachable:

> On each axis, at least `m` pixels of the window's **placement rect** lie
> inside the usable area, where `m` is the smallest of the style's
> `float-margin`, the placement rect's extent and the area's extent.

The placement rect is what the client draws into, after the leaf step's
insets. Measuring there, and not on the tile, is what makes the margin true:
a tile with 32 px inside the area would leave only 25 px of window once the
default gap share and rings are taken off.

```lisp
(clamp-offset rect area margin)   ; → (values dx dy), integers
```

`clamp-offset` is given the placement rect the unclamped tile would have, and
answers how far to move it. Per axis, with the rect at `x` of width `w` and
the area at `ax` of width `aw`:

```
m  = min(margin, w, aw)
x* = clamp(x, ax − w + m, ax + aw − m)
dx = x* − x
```

`floating-tile` moves the tile by that offset. The clamp only moves; it never
resizes. Because the tile and the offset are integers, the moved tile's leaf
step gives the moved placement exactly.

The stored box is not rewritten. The clamp is recomputed for every plan, so
the guarantee survives an output resize, a bar appearing, or a style change.

A float whose placement has no area (a box of zero size, or insets larger
than the tile) is hidden by the leaf step, as a tile is. Nothing in this slice
can make a zero-size box, since the first box comes from a visible tile.

`float-margin` is a new style value, default 32. The perturbed style in
`scripts/perturb-defaults.lisp` sets it to another value (STD-001).

### A tile river cannot take

A box is a fraction, so the tile it gives grows with the area. A box that
was sound when it was made can, in a larger area, give a tile outside the
signed 32-bit range of river's requests. The clamp does not help: it moves a
tile and never resizes it. `sendable-rect` at the applier checks only that a
rect is made of integers.

`evaluate` already refuses a rule's rect on this ground, with
`sendable-rect-p`. `show-floating` applies the same test to each clamped
tile, and signals an error naming the window when it fails:

```lisp
(define-condition unsendable-float (error) ((window …)))
```

`evaluate-cell` handles it as it handles a failing rule (below): a warning,
then the empty plan. The cell shows nothing until the window is tiled again
or the area shrinks. The numbers involved are in the billions of pixels, so
one failure path is preferred to a second kind of hidden float.

While the plan is empty, `toggle-floating` on a tile in that cell does
nothing: a first box is lifted from the plan, and there is none. No tile
there can float until the unsendable float is tiled.

Tiling the window needs no plan, only the focus on it, and then
`toggle-floating`. Two commands give it the focus without a plan:

- `focus-other-layer`, when the seat has a focus in the cell and it is a
  tile.
- `focus-window`, naming the window, in every case. It needs no prior focus,
  so it also serves a seat whose history in the cell is empty. The window's
  id comes from the contexts query, which lists floats (§ Membership).

### show-floating

```lisp
(show-floating plan floating)
  ;; PLAN: a rule plan from EVALUATE. FLOATING: ((child . box) ...).
  ;; → PLAN with one window entry per floating entry appended after the tiles,
  ;;   bottom to top, and FLOATING recorded. PLAN itself, with FLOATING
  ;;   recorded, when FLOATING is empty.
```

For each entry it calls `floating-tile` with the plan's own area and style,
then `item-entries` on the entry's item. A float is always placed visible;
only the leaf step's no-area rule can hide it.

The order of the appended entries is the stacking order (see § Stacking):
entries sorted by how recently their window was focused in `plan-history`,
least recent first, and windows absent from the history before all of those,
in the list's stored order. The sort is stable.

Plan order is therefore stacking order for floats. Among tiles it stays tree
order, which says nothing about stacking; § The pointer deals with that.

### show-zoom

Two changes, detailed in § Zoom: it finds the zoom window by history across
both layers, and it takes the maximised rect from `padded-area`. It reads a
float's marks from the `child` in `plan-floating`.

### The stored plan and the rule plan

`evaluate-cell` is where the merge happens. It already takes the cell and
reads its tree; it now also reads `(floating-input cell)`:

```lisp
(evaluate-cell cell area history style)
  ;; → (show-floating (evaluate tree area history style) (floating-input cell))
```

So `fresh-plan`, which directional focus reads, is the rule plan with floats
and without zoom (DEC-137, DEC-181), and `replan` stores that plan through
`show-zoom`. Neither caller changes shape, and `plan-inputs` stays as it is.

### When there is no plan to merge into

`evaluate-cell` answers the empty plan in two cases today, and keeps doing so:

| Case | Today | With floats |
|---|---|---|
| No area (no output laid out) | the empty plan | the empty plan; the merge is skipped, since it needs an area and a style |
| A rule or reserve signals | a warning, then the empty plan | the same; the merge is skipped |

In both, no window has an entry, so render hides every window of the cell,
floats included (DEC-094). A failing rule therefore hides the floats along
with the tiles until the rule is fixed. That is deliberate: one failure, one
visible state, one warning. The empty plan is current for no layout, so the
next manage sequence evaluates again.

A signal from `show-floating` itself is caught by the same handler and
treated the same way. There are two: a floating entry with no box, which
invariant 3 rules out, and `unsendable-float`.

### Data flow

```mermaid
flowchart TB
  pi["plan-inputs: area, history, style"]
  fi["floating-input cell: ((child . box) ...)"]
  pi --> ec["evaluate-cell cell area history style"]
  ec --> ev["evaluate tree area history style"]
  ev --> ie1["item-entries root (padded-area)"]
  ie1 --> p1["plan: tiles, containers, tree"]
  p1 --> sf["show-floating"]
  ec -->|reads| fi
  fi --> sf
  sf --> ft["floating-tile box area style<br/>scale → round → clamp"]
  ft --> ie2["item-entries window tile"]
  ie2 --> p2["rule plan: tiles + floats, floating recorded"]
  p2 --> sz["show-zoom"]
  sz --> p3["shown plan"]
```

### Tests this section owes

Pure, with plans and boxes as literals; each supplies its own style
(STD-001):

- a box `(0 0 1 1)` gives the placement a maximised window gets, under a
  style with non-negative padding
- under negative padding that pushes the padded area outside the usable area,
  a full-size float is clamped and the maximised placement is not
- a box inside the area gives the scaled, rounded, inset rect (the worked
  example above)
- a box hanging off each of the four edges is moved so that `float-margin`
  pixels of the placement rect remain inside, measured after the insets
- a placement narrower than the margin, and an area narrower than the margin,
  each cap the margin and stay inside
- the clamp never changes a rect's size
- `show-floating` with no floating input changes no entry
- floats follow the tiles in the plan, ordered by focus recency, with
  never-focused floats first in stored order
- a plan of an empty tree with one float has that float's entry, a tree and a
  padded area
- `plan-current-p` is false after a box changes and after a floating entry's
  marks change, and true when neither has
- `evaluate` gives the same plan as before for every existing fixture (the
  refactor to `item-entries` changes nothing)
- through a cell: with no area, and with a rule that signals, the plan is
  empty and has no entry for a float
- `show-floating` signals `unsendable-float` for a box whose tile, in a large
  enough area, exceeds the signed 32-bit range; through a cell that gives a
  warning and the empty plan, and no `:propose` is made
- through a headless session: from that state, a seat with no focus in the
  cell runs `focus-window` on the float and then `toggle-floating`, and the
  cell has a plan again
- the same box in a smaller area gives a proportionally smaller placement
  (criterion 4 across an output resize)

<!-- doctrine:section sec-focus -->
## Focus and commands

### Layers

A cell's windows fall into two layers: the tiles and the floats. A window's
layer is which collection holds it. The *active layer* is the layer of the
cell's focused window. It is never stored: move the focus and it follows.

```lisp
(plan-layer plan window)   ; pure → :floating when WINDOW is in PLAN-FLOATING, else :tiled
```

### One history

A seat has one focus history. Everything this slice derives from focus reads
the same view of it, `seat-focus-history`, which is also what the plan is
evaluated with:

- the active layer
- stacking among floats (§ Stacking)
- the tiled anchor for a window entering the tree (§ The toggle)
- the target of `focus-other-layer`

That view is the *effective* history: while the window switcher (`Super+Tab`)
is previewing a candidate, the candidate counts as most recent, though the
stored history has not changed yet. So a float being previewed is drawn on
top and makes the floats the active layer, exactly as a tile being previewed
is treated today.

One consequence needs stating. A window adopted while a switch is pending is
raised in the stored history, but the candidate stays in front of it. If the
candidate is a float F and the new window is a tile T:

| Then | Focus | Active layer |
|---|---|---|
| during the preview | F | floats |
| the switch commits | F, with T next most recent | floats |
| the switch is cancelled | T | tiles |

T's position is chosen when it is adopted, from the effective history at that
moment: after the most recent tile behind F.

### Which commands respect the layer

| Command | Behaviour |
|---|---|
| `focus-left/right/up/down` | nearest window in the focused window's layer |
| `focus-next`, `focus-previous` | next in the layer's order, wrapping |
| `focus-other-layer` (new, `Super+Alt+v`) | most recent window of the other layer |
| `focus-last`, `switch-window` | unchanged: the cell's whole history, across layers |
| `focus-window`, `raise-or-run`, click | unchanged: any member of the cell |
| tree-edit commands | nothing, while a float has the focus |
| `swap-last` | nothing, unless both windows are tiles (IMP-092) |
| `cycle-root-rule` | unchanged: it names the root, not the focus |

**Directional focus.** `plan-neighbour` keeps its geometry and gains one
condition on a candidate: its layer is the starting window's layer. It still
reads the rule plan, which now holds the floats. Floats may overlap each
other; the existing rule copes, since it compares centres and takes the
strictly-beyond candidates first, then the diagonal fallback.

**Next and previous.** `focus-in-tree-order` becomes `focus-in-layer-order`.
The sequence it walks is the tree's windows in tree order for a tile, and the
floating list in stored order for a float. It must not walk floats in
stacking order: focusing a float raises it, so "previous" in stacking order
would bounce between the top two.

**The other layer.** `focus-other-layer` focuses the first window of the
seat's history in the cell whose layer differs from the focused window's. If
the other layer has windows but none is in the history, it takes the first in
that layer's order. If the other layer is empty, or nothing is focused, it
does nothing.

It sets the focus with `take-focus`, as the directional and next/previous
commands do, and like them it leaves a pending switch alone. Called through
the control socket during a preview, it therefore raises its target in the
stored history while the previewed window stays the effective focus:
committing keeps the previewed window focused with the target next;
cancelling focuses the target. Whether these commands should discard the
switch first is IMP-090, which settles it for the whole family;
`focus-other-layer` joins that family and takes no rule of its own.

### Tree-edit commands on a float

These commands edit the tree around the focused window or the seat's
selection: move, grow, shrink, `swap-next`, `swap-previous`, promote, demote,
group, split, rotate, mirror, equalise, `cycle-rule`, `select-parent`,
`select-child`, and the two sibling-focus commands.

With a float focused they do nothing, silently. They all reach the tree
through five helpers in `src/commands/commands.lisp`: `edit-focused-window`,
`edit-through-seat-selection`, `change-selection`, `focus-sibling` and
`split`. Each of those now starts with one test:

```lisp
(float-focused-p)   ; → true when the current seat's focus in the current cell is a floating entry
```

and does nothing when it holds. The rule is in one place, and no model
function needs to learn about floats. A command added later through these
helpers inherits it.

The test is "a float has the focus", not "a tile has the focus". Without a
focus, or without a seat, each helper behaves as it does today: `cycle-rule`,
`set-rule` and the shaping commands still edit the root.

The focus it reads is the effective one, so a float the switcher is
previewing counts. `focus-sibling` makes the test before it discards a
pending switch: doing nothing also leaves the preview alone.

Two commands change what they do, not whether they act:

- `toggle-fullscreen` and `toggle-maximized` work on a float. They edit the
  occurrence's marks wherever it lives (§ Zoom), so they do not make the
  test.
- `split` on a float sets no hint, so a hint always names a tile.

The move and grow keys are the ones slice B gives a meaning on a float
(§ Sizing and moving a float).

### Sizing and moving a float

`grow-*`, `shrink-*` and `move-*` are the exceptions: those commands reach the
tree through `move-edge` and `move`, not through `edit-focused-window`, so on a
focused float they write its box instead (IMP-111, IMP-109). The keys share the
pointer's geometry: one choke point on the way to the box, and one clamp.

```lisp
(stretched-box box area style edge share)
  ;; → the float's new box: EDGE (:left, :right, :top or :bottom) of its tile
  ;;   moved out by SHARE of that tile's own extent on the edge's axis,
  ;;   positive growing; the side opposite stays; clamped as below
```

`SHARE` is a share of the float's own width (or height), not of a
container's: a float has no container whose extent the tree's DELTA could be,
so the step is relative to the window being resized, and `*resize-step*` a
press is the same proportion of it. The pointer's step is its motion in
pixels, and the two meet in one clamp, so a key press and a drag of the same
total motion land on the same box.

The clamp is `float-room`'s, the area inset by the style's `float-margin` —
the same room a float's position is held in — and a floor, so no edge can close
on the one opposite: a float resized to nothing is RSK-001, a window holding the
focus with nothing to see. Both are applied to the moved edge, whether it went
out or in, and a step the clamp holds back moves nothing; the next reads the
stored box, so no motion is lost.

The floor is the *window's*, the least extent its client will take (§ the
client's floor, below), not the tile's: `float-min-tile` adds the leaf insets the
tile spends on the gap and the reserved ring around the window (7 px a side under
the default style), and the tile's sides keep that. A
floor on the tile alone leaves no window inside the insets, so the float places
nothing and vanishes while keeping the focus — the very thing the floor was for
(a user report on the first build, 2026-12-08). `float-room` caps its margin by
the same least tile, so an area too small for the margin still leaves room for
one.

The floor is a resize's: a box stored smaller (from a config, or left behind by
a style that changed) is displayed as stored, and a float whose insets leave its
placement no area is hidden, as the leaf step hides any window without area
(§ show-floating).

**The floor is the client's, where it gives one.** Exactly one channel says what
the least extent is: `river_window_v1.dimensions_hint`, whose `min_width` and
`min_height` are content pixels in the compositor's logical space (no scale
conversion; the insets are added on top) and 0 for an axis the client has no
preference on — river's reading of `xdg_toplevel.set_min_size`, or of
`WM_NORMAL_HINTS`' `PMinSize` for an Xwayland client. It arrives before the
window is managed and again whenever the client changes its mind, and
`river.lisp`'s handler records it on the window; `window-min-size` reads it, and
`window-least` threads it through the resize geometry as one rect — `+no-least+`
where a client has said nothing — so no level of that geometry takes two
keywords an argument could transpose. `float-min-tile` raises it to
`+float-min-side+`, 100 px a side: a client that
says nothing, or nothing on one axis, is still stopped well short of showing
nothing of itself. A hint below that placeholder is raised to it too — a window
narrower than the ring drawn round it is not one to show.

A floor below the client's own would be worse than none: the client enforces its
minimum whatever is proposed, and a window is not clipped to its placement, so
the stored box would go on shrinking while the window kept drawing large — a
stretch of dead pointer travel on the way back out, and a float restored from
its box smaller than it was. What the floor must *not* be fed is the size the
client last reported: that is a sample of where it is drawn, not the least it
will take, so a pane popped to floating while nearly fullscreen would pin the
floor there and the float could never be made small again (a user report,
2026-12-08, on the first cut of this floor). `float-min-tile` takes the hint and
nothing else. The event's `max_width`/`max_height` are recorded by no one yet:
they matter when a client refuses to grow (IMP-091).

`move-*` on a float moves the box rather than an item among siblings: a float
has no container whose extent its DELTA could be a share of either, so the
step is the same share of the float's own extent, and `moved-box` — the box the
pointer's move drag writes — carries it. One reading of "SHARE of its own
extent, that way" serves both keys, in `side-extent` and `side-offset`.

```lisp
(nudged-box box area style side share)
  ;; → the float's new box: its tile moved towards SIDE (:left, :right, :top
  ;;   or :bottom) by SHARE of that tile's own extent on that axis, the size
  ;;   unchanged, clamped as a moved box is
```

A nudge is therefore the key twin of `drag-under-pointer`, as a grow is of
`drag-resize` (CON-001). Both keys meet their pointer twin on one box: the
same function the step writes, from the box the grab or the last press left.

### Losing the focused window

When the focused window closes or is detached, the focus falls to the next
window of the cell's history, as today, whichever layer it is in.

### Bindings

Two defaults are added to the root keymap: `Super+v` for `toggle-floating`
and `Super+Alt+v` for `focus-other-layer` (rebound from `Super+Shift+v` by
the user, 2026-12-07; C-116, C-134). No test may depend on them;
tests bind their own keys (STD-001).

### Tests this section owes

Pure:

- `plan-neighbour` from a tile ignores a float lying between two tiles, and
  from a float ignores the tiles beneath it
- `plan-neighbour` among overlapping floats answers the nearest centre in the
  direction asked
- the layer order for a float is the floating list's stored order, whatever
  the stacking order

Through a headless session:

- `focus-previous` pressed repeatedly among three floats visits all three
- `focus-other-layer` goes to the most recent window of the other layer and
  back; with the other layer empty it does nothing
- `focus-last` from a float returns to the tile focused before it
- each family of tree-edit command leaves the tree, the floating list and the
  selection unchanged while a float has the focus: one test per helper
- each grow and shrink key moves the side it names of the focused float's
  box, by `*resize-step*` of the float's own extent, and no other side
- a float grown past the margin stops at it, and one shrunk to the floor keeps
  a window of `+float-min-side+` inside a tile of `float-min-tile`
- a dragged side stops at the float's floor whatever size the client reports,
  and the ring, the shadow and the press follow a client drawn larger than its
  placement
- each move key moves the focused float's whole box that way, by the same
  share of the same extent, and its size is unchanged
- a grow or a move key on a float leaves the cell's tree alone
- `cycle-root-rule` still changes the root's rule while a float has the focus
- with no focus, and with no seat, `cycle-rule`, `set-rule` and `rotate-next`
  still edit the root (the existing tests, unchanged)
- `focus-next-sibling` called while the switcher previews a float leaves the
  switch pending
- `focus-other-layer` called while the switcher previews a float leaves the
  preview in place; committing keeps the float focused with the tile next,
  cancelling focuses the tile
- closing the focused float focuses the next window of the history
- a window adopted while the switcher previews a float: committing leaves the
  float focused; cancelling focuses the new tile

<!-- doctrine:section sec-toggle -->
## The toggle and placement

### The toggle

One command, `toggle-floating`, bound to `Super+v`, acts on the focused window
of the current cell. It decides nothing itself; it calls a WM operation beside
`place-in-context`:

```lisp
(toggle-floating-in-context wm seat window context)
```

The two have different names on purpose. `orrery.commands` uses `orrery.wm`,
so a command and a WM function of one name would be one symbol, and
`defcommand` would redefine the WM function. The name follows
`place-in-context` and `move-to-context`.

```mermaid
stateDiagram-v2
  [*] --> Tiled: adopt, attach
  Tiled --> Floating: toggle (box set first if the window has none)
  Floating --> Tiled: toggle (placed by policy, hint and anchor)
  Tiled --> Tiled: toggle refused (no box, and no placement to lift)
  Floating --> [*]: detach, close
  Tiled --> [*]: detach, close
```

Both directions keep the window in the cell (REQ-016 criterion 1), keep its
marks, and keep the focus on it. Because the focus stays on the window, the
active layer follows it (see § Focus). Both clear the seat's selection, which
then stands for the focused window itself: a selection names a level of the
tree above the focus, and that level does not survive the window leaving or
joining the tree.

**Tiled to floating.**

1. If the window has no box, make one (below). If none can be made, stop:
   nothing changes.
2. `float-window`: the `child` moves to the end of the floating list.
3. If the cell's insertion hint names this window, clear it. A hint always
   names a tile.

**Floating to tiled.**

1. Choose a tree position, as for a new window (below).
2. `unfloat-window`: the entry leaves the list and the window enters the tree
   at that position, at weight 1, with its marks.

The box stays on the window. Floating it again reuses the box, with no new
offset (criterion 4).

### The first box

A window floating for the first time is lifted in place: its box is its tile,
moved a little down and right so that it visibly leaves the layout.

```lisp
(lifted-box placement area style)   ; pure → a rect of fractions, or nil when no box can be made
```

| Step | Function | Example (same style as § The plan) |
|---|---|---|
| 1. The window's placement in the rule plan | `plan-placement` on `fresh-plan` | `(11 41 942 1028)` |
| 2. Undo the leaf step's insets | `leaf-outset` (new) | `(4 34 956 1042)`, its tile |
| 3. Move by the style's `float-offset` | — | `(20 50 956 1042)` |
| 4. Express as a fraction of the padded area | `rect-fraction` (new, geometry) | `(2/239 8/521 1/2 1)` |

- Step 1 reads the **rule plan**, not the shown plan. A maximised or
  fullscreen window is lifted from its tile, not from its zoom rect; it stays
  zoomed, since its marks travel with it.
- `leaf-outset` is the inverse of the inset inside `leaf-placement`. Both read
  the four inset amounts from one new function, `(leaf-insets style)`, so the
  two cannot drift apart.
- `rect-fraction (rect of)` is the inverse of `scale-rect`.
- The box is stored as computed. A tile at the right or bottom edge overhangs
  by the offset; the placement clamp (§ The plan) handles that like any other
  overhang.

Placing the new box reproduces the tile moved by the offset, to the pixel:
the tile is an integer rect, the fractions are exact, and so the scale gives
back integers that rounding leaves alone.

**When no box can be made.** `lifted-box` answers nil, and the toggle does
nothing, in two cases:

- The window has no visible placement with area in the rule plan: there is no
  output area, or a rule has hidden the window or given it no room.
- The padded area has no width or no height. A custom rule can still place a
  window visibly then, because a rule's rects are checked only for being
  sendable, and step 4 would divide by zero.

A window the user sees and has focused can be in the first case: a fullscreen
or maximised window is drawn from its zoom rect, whatever its tile. When its
tile has no room, the toggle does nothing, and the window stays zoomed and
tiled. The rule stays single (a first box is lifted from a tile with area) at
the cost of a key that does nothing in a layout with no room for the window.

`float-offset` is a new style value, `(dx dy)` in pixels, default `(16 16)`,
which the perturbed style in `scripts/perturb-defaults.lisp` sets to another
value (STD-001).

### Where a window enters the tree

Three things put a window into a cell's tree: adoption of a new window,
attaching an existing one, and unfloating. All three now ask one function for
the position:

```lisp
(entry-position context cell seat)
  ;; → a tree position: POLICY-POSITION of the context's policy, the cell's
  ;;   tiled anchor for SEAT, and the cell's hint, which is taken.
```

Today `place-in-context` computes this inline and anchors on the seat's
focus. Two things change.

**The anchor is the most recent tile.**

```lisp
(recent-tile history tree)   ; pure → the first window of HISTORY in TREE, or nil
```

`history` is the seat's focus history in the cell, most recent first. While a
tile has the focus, the anchor is that tile and nothing differs from today.
While a float has the focus, the anchor is the tile focused before it. So:

| Focus | `:after-focused` puts a new window | A split hint on tile T |
|---|---|---|
| a tile T | after T (as today) | applies (as today) |
| a float, T focused before it | after T | applies |
| a float, no tile ever focused | last | lapses |

The second row changes the hint's rule. Today a hint applies only when its
target has the focus at the insert (ADR-004 § 4, DEC-025). Here it applies
when its target is the anchor: the focused tile, or, while a float has the
focus, the tile focused before it. A hint can name only a tile (§ Focus), so
it acts where the user last worked in the tiles, whether or not that tile is
visible behind the float (a zoomed float hides it; § Zoom). `policy-position` keeps its signature; the
anchor is passed as its `focused` argument. ADR-004 § 4 and DEC-025 are
amended at reconcile (§ Code impact).

**The caller decides the rest.** `entry-position` only chooses a position.
What surrounds it stays with each caller:

| Caller | Before | After |
|---|---|---|
| `place-in-context` (adopt, attach) | refuses nothing; skips when the cell holds the window | `tree-insert`; focus or remember the window; `tidy-contexts` |
| `toggle-floating-in-context`, floating to tiled | the window is a floating entry | `unfloat-window`; focus unchanged |

A new or attached window always enters the tree, never the floating list.
When it takes the focus, the active layer becomes the tiles.

```mermaid
sequenceDiagram
  participant K as key Super+v
  participant C as toggle-floating-in-context
  participant P as fresh-plan
  participant L as cell
  K->>C: focused window W, a tile
  C->>L: (floating-box cell W)?
  alt no box yet
    C->>P: W's placement in the rule plan
    P-->>C: rect, or none
    Note over C: no box can be made → stop
    C->>L: (setf (floating-box cell W)) (lifted-box …)
  end
  C->>L: float-window W
  Note over L: next manage sequence replans:<br/>W leaves the tiles, appears as a float
```

### Tests this section owes

Pure:

- `lifted-box` of a placement gives a box whose placement is that placement
  moved by `float-offset`, to the pixel (the round trip), for an interior tile
  and for a tile at the area's right and bottom edges before clamping
- `lifted-box` answers nil for a hidden placement, for a placement without
  area, and for a padded area of zero width or height that still holds a
  visible placement
- `leaf-outset` undoes the leaf step's inset for odd and even gaps
- `recent-tile` answers the first history window that is in the tree, skips
  floats, and answers nil for a history with no tile

Through a headless session, each supplying its own keymap and style:

- toggling a tiled window makes it a float in the same context, focused, with
  its tile freed for the others; toggling again returns it to the tree
- a window floated, tiled and floated again has the box it had the first time
- a maximised tile that is floated is still maximised, and returns to a lifted
  box when the zoom ends
- unfloating with a tile focused earlier lands the window after that tile
  under `:after-focused`, and beside it under a split hint
- a window adopted while a float has the focus lands after the most recent
  tile, enters the tree and takes the focus
- unfloating into an empty tree makes the window the only tile
- the toggle on a window with no visible placement changes nothing
- the toggle on a fullscreen window whose tile has no room changes nothing:
  the window stays fullscreen and tiled
- floating the hint's target clears the hint

<!-- doctrine:section sec-stacking -->
## Stacking and render

### Current and target

River keeps a stack of nodes and offers `place_top`. orrery replays the top
of that stack on every render. Today the order is decided in two places:
`render-operations` ends with `(:top focused)`, and `raise-screen-chrome`
then raises every screen-origin chrome surface.

The target stack, bottom to top:

| Layer | Today | Target |
|---|---|---|
| 1. Tiles | as river has them | unchanged |
| 2. The focused window | raised when visible | raised only when it is a visible tile |
| 3. Tab bars | raised | unchanged |
| 4. Floats | — | each visible float raised, least recently focused first |
| 5. Selection outline, swap outlines | raised | raised last, above the floats |

A window's rings are decorations attached to it, and so is its shadow
(§ The shadow). They move in the stack with their window and need nothing
here.

Layer 2 does not apply while a float has the focus. The tiles then lie in
whatever order river's stack holds. That stack is one for all windows,
shared by every context, and showing or hiding a window does not move it in
the stack. So a window raised as a float in another context, and a tile
here, may lie above the tile last raised here. What each render guarantees
is layers 3 to 5: the bars, the floats and the outlines are above every
tile. The order among tiles shows only where a custom rule lets visible
tiles overlap.

### No stored order

The order within layer 4 is the order of the float entries in the plan, which
`show-floating` sorts by focus recency (§ The plan). Focusing a float moves
it to the front of the history, the next plan lists it last, and the next
render raises it last. Nothing stores a stacking order, and no command
raises or lowers a window.

The history is the primary seat's, as for everything else the plan is
evaluated from (`plan-inputs`). A float never focused in the cell lies below
every focused one.

### One list decides the stack

The whole order becomes one pure function, in `src/model/chrome.lisp`, where
chrome keys are already read:

```lisp
(raise-operations plan desired focused)
  ;; PLAN: the shown plan. DESIRED: the desired chrome items. FOCUSED: the
  ;; focused window or nil.
  ;; → operations, bottom to top:
  ;;   (:top FOCUSED)        when FOCUSED is a visible tile of PLAN
  ;;   (:raise-chrome key)   per tab bar of DESIRED, in DESIRED's order
  ;;   (:top window)         per visible float of PLAN, in plan order
  ;;   (:raise-chrome key)   per selection and swap outline strip of DESIRED
```

An example, for tiles A and B in a tabbed container with bar 7, floats C
(older) and D (focused), and the root outlined:

```lisp
((:raise-chrome (:bar 7))
 (:top C)
 (:top D)
 (:raise-chrome (:selection :top)) … (:raise-chrome (:selection :right)))
```

Three things change around it:

- `render-operations` loses its final `(:top focused)`. It answers show,
  position and hide, and nothing about order.
- `raise-screen-chrome` goes. In its place `raise-chrome (wm key)` raises the
  live surface of one key and skips a key with none, as the old loop did.
- `render` sends the list after `apply-chrome`: `send-operation` takes `:top`
  as it does now, and `raise-chrome` takes `:raise-chrome`.

```mermaid
sequenceDiagram
  participant R as render
  participant P as pure layer
  participant V as river
  R->>P: render-operations (shown plan)
  P-->>R: show, position, hide
  R->>V: window requests
  R->>P: chrome-operations (live, desired)
  P-->>R: create, move, draw, destroy
  R->>V: chrome requests
  R->>P: raise-operations (plan, desired, focused)
  P-->>R: tile, bars, floats, outlines
  R->>V: place_top, in that order
```

The applier decides nothing (ADR-003), and the stack is tested as data.

A render sends one `place_top` per visible float. That is the same cost per
float that a tab bar has today.

### Showing a float

A float's entry is a window entry like any other, so the existing operations
serve it unchanged:

- `arrange-operations` proposes its placement's size.
- `window-render-operations` shows it and positions it, aligning a client
  smaller than its placement as it does in a tile.
- A float whose placement has no area is hidden by the leaf step, and render
  hides it.

A float hanging over the left or top edge has a negative position, which
`set_position` accepts. Render does not clip: an overhanging float is drawn
where its placement says. orrery lays out one output, so what river does
with the part beyond that output's edge is not decided here.

### Under a zoom

`show-zoom` hides every entry but the zoom window's, and every container
entry (§ Zoom). The stack then has one visible window and no bars, and
`raise-operations` answers at most that window (when it is a tile) or that
float, and the outlines.

### Tests this section owes

Pure, on plans and chrome items written as literals:

- with a tile focused: the tile, then the bars, then the floats in plan
  order, then the outlines
- with a float focused: no tile is raised, and the focused float is the last
  window raised
- a hidden float, and a hidden focused tile, are not raised
- swap outlines are raised after the floats
- with no floats and a tile focused, the list is today's order: the tile, the
  bars, the outlines
- `render-operations` answers no `:top`

Through a headless session, each supplying its own keymap and style:

- of two overlapping floats, focusing the lower one makes it the last window
  raised in the next render
- a new tile adopted while floats exist is raised before the bars, and the
  floats after them
- `focus-last` between a float and a tile leaves the float above the tile

<!-- doctrine:section sec-zoom -->
## Zoom

Fullscreen and maximised work on a float as they do on a tile. This section
says which window's zoom a plan shows, where the rects come from once the
tree may be empty, and how the marks are written.

### Current and target

| | Today | Target |
|---|---|---|
| The zoom window | the root's active leaf | the cell's active occurrence, a tile or a float |
| Its marks | on its tree `child` | on its `child`, in the tree or the floating list |
| The maximised rect | the root container entry's rect | `(padded-area area style)` |
| A plan of an empty tree | never shows a zoom | shows the zoom of its active float |
| The other entries | hidden, containers too | the same, floats included |

### The active occurrence

```lisp
(active-occurrence plan)
  ;; → the child whose zoom PLAN shows, or nil for a plan with no window:
  ;;   1. of the first window of PLAN-HISTORY that has an entry in PLAN;
  ;;   2. else the tree's active leaf, as today;
  ;;   3. else the last floating entry in plan order, the topmost float.
```

The `child` is looked up in `plan-tree`, then among the entries of
`plan-floating`. Both are on the plan, so `show-zoom` reads no container
entry and works on a plan of an empty tree.

For a cell with no floats this is the window today's walk finds: the active
leaf is the tree's most recently focused window. Rule 3 gives a cell with
floats and no history the same treatment rule 2 gives a cell with tiles and
no history.

Only the active occurrence shows a zoom. So with a maximised tile T and a
float F:

| Focus | The plan shows |
|---|---|
| T | T maximised; F and the other tiles hidden |
| F, not zoomed | no zoom: T in its tile, F above it |
| F, maximised | F maximised; every tile hidden |

T's mark stays on while F has the focus, and T is maximised again when the
focus returns. That is how a marked tile already behaves when another tile
takes the focus.

### The rects

```lisp
(zoom-placement zoom padded-rect output-rect style)
```

- **Fullscreen:** the whole output rect, as today.
- **Maximised:** the padded area through the leaf step. `show-zoom` passes
  `(padded-area (plan-area plan) (plan-style plan))`. The root entry's rect
  is that rect rounded, and the leaf step rounds its input, so a tile's
  maximised placement is the pixels it is today.

Neither rect is clamped, and neither reads the box. A zoomed float keeps its
box and returns to it when the zoom ends.

A zoomed float has the rings the existing rule gives a zoomed tile: none
when fullscreen. It has no shadow (§ The shadow).

### Ending a zoom with no room

A zoomed window's ordinary placement can lose its area while the zoom
covers it: a strut appears or the style changes, and a float's box, or a
tile, comes to nothing after the insets. The zoom hides that, since the zoom
rect does not depend on the placement. When the zoom then ends, the plan has
the window hidden, with no area:

| Moment | Operations for the window |
|---|---|
| The zoom ends | `:inform-not-fullscreen`, `:exit-fullscreen`; no `:propose`, since the placement has no area; `:hide` |
| Its placement has area again | `:propose` from arrange, then `:show` and `:position` from the render of the same cycle |

The window is never shown at a size or position the plan did not give it.
The operation functions already behave so for a tile, and a float takes the
same path; the case gains a test.

### Writing the marks

Three places write an occurrence's marks today, each with its own
`edit-tree` and `tree-set-marks`: `toggle-zoom`, `client-requests` and
`move-to-context`. They become callers of one WM function:

```lisp
(edit-marks cell window function)
  ;; Replace the marks of WINDOW's occurrence in CELL by (funcall FUNCTION
  ;; marks), in whichever collection holds it. Nothing when CELL does not
  ;; hold WINDOW.
```

It decides through `with-occurrence-marks` (§ State) and writes through
`edit-tree` or `edit-floating`, whichever collection changed.

- `toggle-fullscreen` and `toggle-maximized` read the focused window and call
  `edit-marks` with the existing `toggled-marks` table. They do not make the
  `float-focused-p` test (§ Focus), since they edit no tree structure.
- `client-requests` clears the zoom's mark on every occurrence of the window,
  floating ones included (DEC-157).

What the client is told does not change. `zoom-operations` walks the plan's
window entries, which now include the floats, and a float's client stays
tiled on all four sides (DEC-191).

### One window, floated and zoomed

The case that needs the plan's `tree` slot and `padded-area`: a cell whose
only window floats.

| Step | Tree | Floating list | The shown plan |
|---|---|---|---|
| 1. one tile W | `(W)` | empty | W in the whole padded area |
| 2. `toggle-floating` | empty | `(W)` | W at its lifted box; no container entry |
| 3. `toggle-maximized` | empty | `(W :maximized :on)` | W at the maximised placement, equal to step 1's |
| 4. `toggle-maximized` | empty | `(W)`, the zoom ended | W at its box, as in step 2 |
| 5. `toggle-floating` | `(W)` | empty | as in step 1 |

Steps 2 to 4 have no root container entry. Each still has a plan that is
current for the cell, since `plan-tree` is a slot (§ The plan).

### Tests this section owes

Pure, on plans written as literals:

- the active occurrence is the most recently focused window with an entry,
  whichever layer it is in
- with no history it is the tree's active leaf, and with an empty tree the
  topmost float
- a maximised float in a plan of an empty tree gets the placement a
  maximised lone tile gets in the same area and style
- a fullscreen float gets the output rect, and every other entry, tile or
  float, and every container entry is hidden
- a float with the focus and no zoom, over a maximised tile: the plan shows
  no zoom, and the tile has its tile's placement
- a maximised tile hides the floats
- `show-zoom` on a plan with no window answers the plan
- a fullscreen float whose box has no area after the insets: ending the zoom
  gives the exit operations and `:hide`, with no `:propose` or `:position`;
  with the area restored, `:propose` and `:position` come with the `:show`

Through a headless session, each supplying its own keymap and style:

- the five steps above in a one-window cell, with the placement checked at
  each
- `toggle-fullscreen` on a float tells its client it is fullscreen, and the
  second toggle tells it that it is not
- a client's fullscreen request clears the fullscreen mark on a tiled
  occurrence in one context and on a floating one in another

<!-- doctrine:section sec-membership -->
## Membership, context moves and the pointer

### Membership

Today "the windows of a cell" is spelled `(tree-windows (cell-tree cell))` at
each place that asks. With floats that answer is incomplete, so the question
gets one function in the WM layer:

```lisp
(cell-windows cell)   ; → the tree's windows in tree order, then the floating windows in stored order
```

The floats come in the list's stored order, not in stacking order: stacking
needs a seat's history, and membership must not depend on a seat.

| Reader | Today reads | Effect of reading `cell-windows` |
|---|---|---|
| `cell-holds-p` | the tree | a float is a member |
| `window-contexts`, `window-cells`, the orphans query | `cell-holds-p` | follow, unchanged |
| `click-focus`, `focus-window`, `raise-or-run` | `cell-holds-p` | a float can be focused by a click or by name |
| `place-in-context` | `cell-holds-p` | attaching a window that floats there changes nothing |
| `detach-from-context` | `cell-holds-p` | a float can be detached; `cell-remove-windows` drops its entry (§ State) |
| `context-blank-p` | the tree | a context holding only floats is not blank, so the sequence rules keep it |
| `remove-context`'s orphan count | the tree | floats are counted |
| the contexts query | the tree | floats are listed, after the tiles |

Readers that mean the tree keep reading the tree: tree-order focus for the
tiles (§ Focus), the tab labels, and a drag's check that its window is still
a leaf.

Focus history needs no change. An occurrence is `(cell . window)` whichever
collection holds the window, and `forget-occurrences` is called by the same
callers as today (invariant 4, § State).

### Context moves

`move-to-context` carries the whole occurrence: its marks, and whether it
floats. Its checks are unchanged. What follows them depends on two facts:

| The occurrence in the source | The destination holds the window | Result |
|---|---|---|
| a tile | no | as today: the window enters the destination's tree through `entry-position`, takes the source's marks, and leaves the source |
| a float | no | the window enters the destination's floating list with the source's marks, and leaves the source |
| either | yes | the window only leaves the source; the destination's occurrence keeps its own layer and its own marks |

A window that arrives as a float keeps its box, which is per window, so
invariant 3 holds without a step for it. It is given the focus or remembered
exactly as an attached tile is.

That last part is shared. `place-in-context` ends by focusing the window when
the context is current, remembering it otherwise, and tidying the sequence.
Those three lines become a function both arrivals call:

```lisp
(window-arrived wm seat window context)
  ;; Give SEAT the focus on WINDOW when CONTEXT is current, else remember it
  ;; last there; then TIDY-CONTEXTS.
```

```mermaid
flowchart TB
  m[move-to-context] --> c{destination holds W?}
  c -->|yes| d[detach from source]
  c -->|no| l{W floats in source?}
  l -->|no| a["attach-to-context<br/>(entry-position, tree-insert, window-arrived)"]
  a --> em["edit-marks: the source's marks"]
  l -->|yes| af["add-floating: a fresh child with the source's marks"]
  af --> wa[window-arrived]
  em --> d
  wa --> d
```

The source's marks are read with `occurrence-marks` (§ State), from whichever
collection holds the occurrence. The existing rule stands for both arrivals:
if entering the destination signals, the window stays in the source.

A plain attach is not a move. A window that floats in one context and is
attached to another enters that one's tree, unmarked, as today.

### The pointer

Three things read what is under the pointer: the press that starts a drag,
the swap drag's target outline, and the swap's drop. They read one function,
today `hit-tile`. It keeps its name, and "tile" keeps its meaning in the
plan: a window entry's rect in the plan, a float's included.

```lisp
(hit-tile plan point)
  ;; → the window under POINT, or nil:
  ;;   1. the visible float whose rect holds POINT that is last in plan
  ;;      order, the topmost;
  ;;   2. else, among the visible tiles holding POINT, the focused window of
  ;;      PLAN's history, then the earliest in plan order (as today).
```

**The boundary is the drawn rect.** A hit is decided on what orrery draws for
the window — `hit-rect`: the placement rect the plan gave, grown by every ring
the style draws around it, reserved or not, the placement itself under no style
— for a float as for a tile, and never on what the client drew (IMP-112). What
is not drawn is not hit. The rings lie outside the placement, so a press on a
window's own border is a press on the window, which is where a resize is
grabbed and, on a float at its floor, much of what is left of it. The gap
between the window and its tile's edge is drawn by nothing and stays dead; the
shadow lies below the window and outside the drawn border, and is nobody's.

River lets a client take a size other than the one proposed. A smaller
client is centred in its rect, and the space around it still hits, since the
drawn rect holds the placement. A larger one is put at the rect's origin and
overflows it: the window *drawn* is then the size the client reports, so the
drawn rect is that size, and a point on the overflow is a point on the window.
A float therefore blocks a drag over everything drawn for it and nothing more.
The drags on floats (IMP-109, IMP-111) inherit this boundary as it is.

**The drawn rect is what the client draws.** `hit-rect` and the chrome read one
function, `window-drawn-rect`, `(placement-rect, size-of window)` → the
placement where the client reports no larger a size, else the reported size at
the placement's origin — river puts a larger client at the rect's origin, so the
reported size alone places it. So the ring goes round the window drawn, not the
space proposed (a user report, 2026-12-08: a float squeezed to its floor showed
the border cutting through the terminal that would not shrink to match), and the
shadow follows it. `size-of` is the caller's, so the plan stays free of river.

Rule 2 is today's rule, kept as it is. Taking the last entry in plan order
for every window would have changed which of two overlapping tiles a drag
grabs.

When a float has the focus, rule 2 falls to plan order, which may differ
from river's stack where a custom rule overlaps visible tiles (§ Stacking).
The same gap exists today whenever the focused tile is not under the
pointer; it is not widened here.

**Drags.** A float is dragged, and nothing beneath it is:

| The pointer is over | A press bound to a drag | A swap drag passing over or dropped |
|---|---|---|
| a tile | starts the drag, as today | targets the tile, as today |
| a float | a swap binding starts a move of the float; a resize binding starts a grow of the float's sides | no target: no outline, and a drop does nothing |
| a float lying over a tile | a move or a grow of the float | no target; the float blocks the tile beneath it |

All of it comes from one test on the hit, made in `site-drag`, which answers
what a press over the hit starts:

- a `:swap` request over a float gives `:move` of that float, and
  `drag-target` answers nil for one, so a drop does nothing. A press bound to
  `drag-resize` gives `:grow`, with the sides `grid-edges` picks from the
  float's own rect, as `resize-edges` picks a tile's from the plan.
- a `:move` and a `:grow` step rewrite the float's box, so their premise is
  the float's membership in the floating input, not the tree or the plan the
  grab found (`drag-live-p`): a drag may not read its own write as a foreign
  change. The swap keeps the tree's premise.
- every step is a function of the total motion since the grab, applied to the
  box the grab held: a step the clamp holds back leaves no blind zone, and
  the release's motion is the one the user saw last.

A press on a float still focuses it when the button is bound to
`click-focus`, since that reads membership and not the hit test.

**Liveness.** A swap drag may act only on what the user saw. Two existing
checks carry that over to floats without new code:

- `plan-tiles` and `same-tiles-p` walk every window entry, so a float that
  appears, goes or changes its rect ends a running swap drag.
- `plan-current-p` now compares the floating input (§ The plan).
  `drag-live-p` and `drag-start-site` pass it, as they pass the tree.

"What the user saw" is the last plan rendered. A change that reaches orrery
in an earlier manage sequence than the release is rendered, and
`settle-drags` ends the drag in that sequence. A change in the same sequence
as the release is never shown, and the order of the two decides:

- A change handled before the release that alters what the drop checks (the
  tree, which a cleared mark replaces, the floating input, the history or
  the fresh layout) vetoes the drop.
- A change that alters none of them, such as a client's fullscreen request
  on a window with no mark to clear, sets only the request flag. The drop
  acts on the plan the user saw, and the zoom shows after it, as if the
  request had come just after the release.

Both outcomes match a serial order of the two events with no frame between
them. Floats add no case: a focused float's marks are in the floating input,
which the drop checks.

### Tests this section owes

Pure, on plans written as literals:

- a point over a float that lies over a tile hits the float
- of two overlapping floats, the later in plan order is hit
- a hidden float is never hit
- a point outside a float's rect hits the tile beneath, whatever size the
  float's client reports
- two overlapping tiles: the focused one is hit, else the earlier in plan
  order, with and without a float in the plan
- `drag-target` is nil for a point over a float, with a tile beneath it or
  not
- `site-drag` answers `:grow` for a resize request over a float and `:move`
  for a swap request over one
- `same-tiles-p` is false after a float entry is added and after one's rect
  changes

Through a headless session, each supplying its own keymap and style:

- moving a floating window to a context that does not hold it: it floats
  there with the same box and marks, and is gone from the source
- moving a floating window to a context that holds it as a tile: it stays a
  tile there with that occurrence's marks, and is gone from the source
- moving a tiled, maximised window: it arrives tiled and maximised, as today
- attaching a window that floats elsewhere puts it in the tree, unmarked
- a context whose only window floats is not blank and survives tidying
- removing a context counts its floats among the orphans
- the contexts query lists a context's floats after its tiles
- detaching the focused float removes its entry, and the focus falls to the
  next window of the history
- a click on a float focuses it
- a swap drag started on a tile and released over a float swaps nothing
- a move drag on a float follows the pointer, and the tile it was lifted from
  keeps its rect
- a swap drag over a float starts a move, and the float comes to the front
- a grow drag on a float widens it by the release frame's motion, the
  opposite side staying
- a drag that unfloats its window ends, and its later motion does nothing

<!-- doctrine:section sec-shadow -->
## The shadow

A float casts a small shadow down and to the right, so it reads as lying
above the tiles even when its rings match theirs. Nothing else in this slice
depends on it (§ Overview, Size).

### What is drawn

The shadow is made of *layers*, all of one colour. A layer has an offset `d`
in pixels. It shows where the float's border box, moved `d` right and `d`
down, is not covered by the border box itself: a strip down the right side
and a strip along the bottom.

```
        border box (bw × bh at bx, by)
   ┌──────────────────┐
   │                  ├─┐  ← right strip: d wide, bh tall,
   │                  │ │    from by + d; owns the corner
   │                  │ │
   └─┬────────────────┘ │
     └──────────────────┘  ← bottom strip: bw − d wide, d tall,
                              from bx + d
```

| Strip | x | y | width | height |
|---|---|---|---|---|
| right | `bx + max(bw, d)` | `by + d` | `min(bw, d)` | `bh` |
| bottom | `bx + d` | `by + max(bh, d)` | `bw − d` | `min(bh, d)` |

The right strip is the part of the moved box right of the border box; the
bottom strip is the rest of it below the border box. The `max` and `min`
cover a box smaller than the offset, where the picture above does not apply:

| Border box, with `d` = 6 | Right strip | Bottom strip |
|---|---|---|
| 100 × 50, the usual case | 6 × 50 at `(bx+100, by+6)` | 94 × 6 at `(bx+6, by+50)` |
| 4 × 10, narrower than `d` | 4 × 10 at `(bx+6, by+6)`: the whole moved box | none: its width is not positive |
| 10 × 4, shorter than `d` | 6 × 4 at `(bx+10, by+6)` | 4 × 4 at `(bx+6, by+6)` |

In each row the two strips together are exactly the moved box less the
border box.

The border box is `border-box` of the float's placement rect: the rect grown
by the reserved ring width. Each strip is one fill of the shadow's colour.

The default is two layers, 3 px and 6 px, each black at 8 % alpha
(`#00000014`). Where they overlap, in the first 3 px, the shadow is darker;
that step is the whole of its softness.

Only the uncovered part is drawn, as strips, where DEC-184 spoke of two
fills the size of the border box. An opaque window looks the same either
way. The strips differ in two respects: a translucent client is not darkened
from behind, and a buffer is a few pixels wide, not the size of the window.

### Which windows

A window entry of the shown plan casts a shadow when all of these hold:

- it is a float (`plan-layer`)
- its placement is visible and has area
- the plan shows no zoom on it (DEC-186)

Under any zoom every other entry is hidden, so a plan that shows a zoom has
no shadow at all.

### As chrome

A shadow strip is a chrome item, made, moved, redrawn and destroyed by the
reconcile that serves ring strips.

```lisp
(shadow-strip-rects border-box d)   ; pure → the right and bottom rects of the table above, those with area
```

```lisp
(shadow-key window layer edge)   ; → (:shadow window layer edge); LAYER counts from 0, EDGE is :right or :bottom
(shadow-strips plan size-of)     ; → chrome items, per float in plan order, per layer
```

`desired-chrome` appends `shadow-strips` after the ring strips. A strip
without area gives no item.

An item's origin is relative to the window's client, as a ring strip's is:
the strip's planned position less the position `align` gives the client. So
a shadow follows a client smaller than its placement, with its rings.

```lisp
(:window-below window dx dy)   ; new origin kind, beside (:window window dx dy)
```

It differs from `:window` in two places, both in `give-chrome-role`;
`place-chrome` sets the offset the same way for both.

- It asks river for `get_decoration_below`, which river draws beneath the
  window's content, where `:window` asks for `get_decoration_above`.
- It gives the surface an empty input region, with `clear-input-region`, as a
  screen item gets. River counts a decoration's input region as part of its
  window's area, so a shadow that kept its region would make the float answer
  a click on a tile the shadow falls on. A ring keeps its region: a ring is
  part of its window. The region is set when the role is given, before the
  surface's first commit.

A shadow is therefore outside the float for the pointer on both sides: river
sends its pixels to whatever lies beneath, and orrery's own hit test reads
the drawn rect, the border box, which the shadow lies outside (§ The pointer).

Below the window is the right place for three reasons. The shadow can never
cover the window's own content, even where a client overflows its rect. A
ring that is not reserved lies outside the border box, above the window, and
so is drawn over the shadow. And the decoration moves in the stack with its
window, so a float's shadow falls on the tiles and on lower floats, and
higher floats cover it (§ Stacking).

River leaves the order among one window's decorations below undefined, and
the layers overlap. Two translucent fills of one colour give the same pixels
in either order; two colours would not. That is why the shadow has one
colour and not one per layer.

Two readers of chrome keys learn the new kind:

- `window-chrome-p` (`src/wm/chrome.lisp`), which finds the chrome to destroy
  when river closes a window, accepts a shadow key of the window as well as a
  ring key. `chrome-key-window` answers for both.
- `raise-operations` (§ Stacking) ignores it: a shadow has a window origin
  and is never raised.

### Style

One new style value holds the shadow, checked as rings are:

```lisp
:float-shadow '((3 6) "#00000014")   ; (offsets colour); nil for no shadow
```

Each offset is a positive integer and makes one layer; the colour is a
colour designator. The perturbed style in `scripts/perturb-defaults.lisp`
sets other offsets and another colour (STD-001).

### Tests this section owes

Pure, on plans written as literals, each with its own style:

- a visible float gives, per layer, a right and a bottom strip with the
  rects of the table above, measured from its border box
- a tile gives none; a hidden float gives none; a float without area gives
  none
- a plan showing a zoom gives none, whether the zoom window is that float,
  another float or a tile
- `shadow-strip-rects` for the three rows of the small-box table: the usual
  case, a box narrower than the offset and a box shorter than it; in each the
  strips cover the moved box less the border box, pixel for pixel
- with `:float-shadow` nil there are no shadow items
- the origin follows the client's reported size, as a ring strip's does
- an invalid shadow (an offset that is not a positive integer, a bad colour)
  is refused by `make-style`

Through a headless session:

- floating a window creates its shadow decorations below it, and tiling it
  again destroys them
- a click on a pixel that only a float's shadow covers focuses the tile
  beneath it
- closing a float destroys its shadow with its rings

<!-- doctrine:section sec-impact -->
## Code impact and governance

### Code impact

Paths and the changes each takes. Functions are named in the sections above;
this table is the index.

| Path | Change |
|---|---|
| `src/model/geometry.lisp` | new `scale-rect`, `rect-fraction`, `clamp-offset` |
| `src/model/style.lisp` | new `rings-width` (IMP-112); new style values `float-offset`, `float-margin`, `float-shadow`, with their checks; `style-with` carries all three, so `set-style` of another value keeps them |
| `src/model/tree.lisp` | new `floated`, `unfloated`, `floating-windows`, `floating-entry`, `occurrence-marks`, `with-occurrence-marks`, `without-windows`, `recent-tile` |
| `src/model/plan.lisp` | plan slots `tree` and `floating`; `plan-with`, `plan-current-p`; new `padded-area`, `item-entries`, `leaf-insets`, `leaf-outset`, `floating-tile`, `show-floating`, `unsendable-float`, `plan-layer`, `active-occurrence`, `lifted-box`, `hit-rect`; `show-zoom`, `zoom-placement` and `hit-tile` changed; `render-operations` loses `:top` |
| `src/model/neighbour.lisp` | `plan-neighbour` keeps to the starting window's layer |
| `src/model/drag.lisp` | `drag-live-p` passes the floating input; `drag-target` answers nil on a float |
| `src/model/chrome.lisp` | new `shadow-key`, `shadow-strip-rects`, `shadow-strips`, `raise-operations`; `desired-chrome` and `chrome-key-window` extended |
| `src/wm/wm.lisp` | window slot `floating-box`; `render` sends the raise list; `client-requests` uses `edit-marks` |
| `src/wm/cell.lisp` | cell slot `floating`; new `edit-floating`, `float-window`, `unfloat-window`, `add-floating`, `floating-box`, `floating-input`, `cell-windows`, `edit-marks`; `cell-remove-windows` and `evaluate-cell` changed; the default style gains the three values |
| `src/wm/context.lisp` | membership readers use `cell-windows`; new `entry-position`, `window-arrived`, `toggle-floating-in-context`; `place-in-context` and `move-to-context` changed |
| `src/wm/chrome.lisp` | `:window-below` role with an empty input region; `raise-chrome` replaces `raise-screen-chrome`; `window-chrome-p` accepts shadow keys |
| `src/wm/seat.lisp` | `click-focus` docstring: the cell holds the window, tiled or floating |
| `src/wm/drag.lisp` | `start-drag` refuses a float; `drag-start-site` and `drag-live-in-p` pass the floating input |
| `src/commands/commands.lisp` | new commands `toggle-floating`, `focus-other-layer`; new `float-focused-p` in the five helpers; `focus-in-layer-order`; `toggle-zoom` and `swap-last` changed; two default bindings |
| `src/commands/queries.lisp` | the contexts query lists `cell-windows` |
| `src/packages.lisp` | exports for the new names |
| `scripts/perturb-defaults.lisp` | the perturbed style sets the three new values |
| `README.md` | the default keys list gains `Super+v` and `Super+Alt+v` |
| `t/` | new and changed tests per § Verification; helpers under `t/fixtures/` |

Layering (ADR-003): every new decision is in `src/model/` and pure. The
`src/wm/` and `src/commands/` changes read state, call those functions and
write the result. No model function names a cell, a seat or a river object.

Nothing in `src/river/`, `src/foreign/` or `src/session/` changes. River's
requests are generated from the protocol description, so
`get_decoration_below` needs no binding written: `src/packages.lisp` imports
its name beside `get_decoration_above`'s. `place_top`, `set_position` and
`set_offset` are in use already.

### How the binding rules are met

| Rule | How this design meets it |
|---|---|
| ADR-001: Common Lisp client of river | no new process or protocol; three requests river already offers |
| ADR-002: the WM thread owns all state | the floating list and the box are written only by the writers of § State, on the WM thread, inside one command |
| ADR-003: pure decisions below, thin appliers above | see Layering above; the stack order in particular moves from an applier into `raise-operations` |
| ADR-004: stored tree, derived geometry, published plan | a float's rect is derived each plan from its box and is read only from the plan; § 4 (the hint) and § 7 are amended (below) |
| ADR-005: one layout per cell, a window in many cells | whether a window floats is per cell; amended (below) to say a cell holds a tree and a floating list, and that a float's box is shared by the window's cells |
| POL-001, POL-002 | § Verification, Evidence for closure |
| STD-001, STD-002, STD-003 | § Verification, Shared support |
| SPEC-002: the rule contract | untouched: `evaluate` calls rules as before, and floats never reach a rule |

### Records to change at reconcile

Through a revision (REV), since these are accepted governance:

| Record | Change |
|---|---|
| ADR-004 § 4 | a split hint applies when its target is the cell's tiled anchor (§ The toggle), not only when it has the focus |
| ADR-004 § 7 and its diagram | they put floating boxes on the cell; the cell holds the floating list and the window holds the box |
| ADR-005 | a cell holds a tree and a floating list; a window's occurrence in a cell is in one of them. One exception to "position in one membership says nothing about another": whether a window floats stays per cell, but the box that gives a float its geometry is per window for now, shared by every cell where it floats (REQ-016 criterion 4; per occurrence is IMP-094) |
| CPT-001 (the cell concept) | the same |
| REQ-038 | see below |
| SPEC-002 | the "future work" line that names floating |

REQ-038 says the plan is a pure, complete and exact function of its inputs,
and states it of `evaluate`. Two things must stay distinct in the amendment:

- **`evaluate` keeps its contract, unchanged.** It is a pure function of
  `(tree, area, history, style)`; its plan has exactly one window entry per
  window in the tree and one container entry per non-empty container; the
  empty tree gives the empty plan. No existing criterion is reworded.
- **The rule plan gains a statement and a criterion of its own.** The rule
  plan of a cell is `evaluate` followed by `show-floating`, a pure function
  of `(tree, floating input, area, history, style)`. When both succeed, it
  has exactly one window entry for each occurrence in the cell, tiled or
  floating, the tiles first. A cell whose tree is empty still has one entry
  per floating window, and no container entry. A floating entry's rect is an
  integer rect, as a tile's is.
- **The fallback is stated apart.** With no area, or when a rule or
  `show-floating` signals, `evaluate-cell` answers the empty plan, which has
  no entries (§ The plan). The completeness criterion does not cover it.

Wording of earlier decisions that this design widens:

| Record | Change |
|---|---|
| DEC-025 | the hint applies when its target is the anchor (as ADR-004 § 4 above) |
| DEC-095 | every history entry's window is a member of its cell, tiled or floating |
| DEC-096 | a membership is a tree leaf or a floating entry |
| DEC-100 | the window struct may hold state orrery owns for the window as a whole (SL-015 refines it too; the second to land fits the first) |
| DEC-128 | the pointer hits floats first, topmost first, then a tile by the existing rule |
| DEC-137, DEC-145 | the rule plan includes the floats; the shown plan is the rule plan through `show-zoom` |

This slice's own decisions, where drafting and review refined them. The
design states the refined form; reconcile decides whether to amend each
record or leave the design as the statement:

| Decision | Refined to |
|---|---|
| DEC-180, DEC-181, DEC-186 | a floating entry is a `child`; the pure layer is given `((child . box) ...)` as data (DEC-189) |
| DEC-182 | the whole stack is one pure list, not a split of the chrome raise; the order among tiles is river's |
| DEC-183 | one anchor for adopt, attach and unfloat (DEC-190) |
| DEC-184 | shadow strips, one colour, one style value; the first box is not clamped when stored |
| DEC-185 | the margin is measured on the placement rect; placement classes are withdrawn (DEC-192) |
| DEC-186 | a third rule for the active occurrence; `padded-area` for the maximised rect |
| DEC-187 | `cell-windows` lists floats in stored order; the hit test keeps the tile tie-break |
| DEC-188 | the guard is "a float has the focus", so root edits without a focus stand |

Backlog: IMP-053 is resolved by this slice. IMP-090 gains a note that
`focus-other-layer` joins the commands it lists. IMP-091 (slice B), IMP-092,
IMP-093 and IMP-094 stand as written. IMP-052 is untouched.

### What stays open

No question blocks the plan. Three things are carried knowingly:

- **A request never sent before.** `get_decoration_below` is in the protocol
  text and bound, but orrery has not exercised it. The integration list has
  the test, and the shadow is the part to cut if river surprises (§ Overview,
  Size).
- **Overhang past the output.** What river draws of a float beyond the one
  laid-out output is not decided here (§ Stacking).
- **Overlapping tiles with a float focused.** The hit test and river's stack
  can disagree there, as they can today without floats (§ The pointer).

<!-- doctrine:section sec-verification -->
## Verification

Each section above lists the tests it owes. This section says where they
run, what support they share, which existing tests change, and what
evidence closes the slice.

### Three tiers

| Tier | Runs | What it covers here |
|---|---|---|
| Pure | `just test`, no WM | every function marked *pure* above: geometry, the tree and list edits, the plan steps, the hit test, chrome items, the raise list |
| WM | `just test`, on `make-test-wm` with recorded requests | commands, cell writers, context moves, drags, operations sent, focus and history |
| Integration | `just integration`, a headless river with real clients | only what needs river's own behaviour: the list below |

Where a section says "through a headless session", it means the WM tier
unless the test is in the integration list. Decisions are tested as pure
functions wherever they are pure; the integration tier stays small.

### The integration list

Each of these depends on something only river can answer:

| Test | What only river shows |
|---|---|
| Toggle a window to floating and back in one context; it stays shown and focused (criterion 1) | the whole path against a real client |
| A float keeps its box across a toggle and a change of the layout area (a live padding change; the headless suite cannot resize an output, C-335) (criterion 4) | real dimensions acknowledged by a client |
| A float with shadows renders: the record shows `get_decoration_below` on the float and a commit of a non-null buffer on that decoration's surface, and the session survives with no protocol error | `get_decoration_below`, which orrery has never sent; chrome errors are caught, so only a positive witness shows the shadow was sent (as `t/chrome-headless.lisp` does for other chrome) |
| A float hanging over the left edge is shown | `set_position` with a negative coordinate |
| A click where a float lies over a tile focuses the float | river's stack after `place_top` |
| A click on a pixel only a shadow covers focuses the tile beneath | the empty input region on a decoration |
| A float made fullscreen and back returns to its box | fullscreen enter and exit on a window orrery positions itself |

### Shared support

New helpers go in `t/fixtures/`, one per idea (STD-003). Each extends a
helper that exists where one fits.

| File | Helper | Idea |
|---|---|---|
| `plans.lisp` | `evaluated-plan` gains `:floating ((window box marks) ...)` | a rule plan with floats, from literals |
| `plans.lisp` | `show-in-output`, as it is | that plan through `show-zoom`; extended with an output argument only if a test needs another output |
| `wm.lisp` | `make-test-wm` gains `:floating` | a test WM whose current cell has floats with boxes |
| `wm.lisp` | `floating-form` | a cell's floating list as `((window . marks) ...)`, beside `cell-tree-form` |
| `styles.lisp` | a float style | a style with explicit `float-offset`, `float-margin` and `float-shadow` |

No test reads a shipped default. Each supplies its style and its keymap, and
binds the two new commands to keys of its own (STD-001).

That leaves the two shipped bindings themselves, `Super+v` and
`Super+Alt+v`, untested, and it must: STD-001 has a test that only pins a
default deleted, and the perturbation run empties the root keymap, so such a
test would fail POL-002. They are verified by reading (an agent-verified
criterion at audit): the two declarations in the root keymap name the right
commands, and the default keys list in `README.md` agrees with them. Test names and assertions state behaviour: what the
user sees or what river is sent, not the shape of a struct (STD-002).

### Existing tests that change

| What changes | Tests affected | How |
|---|---|---|
| `render-operations` answers no `:top` | plan and arrangement tests that expect the final `(:top focused)` | the expectation moves to `raise-operations` |
| `raise-screen-chrome` is replaced | chrome applier tests | they drive the raise list through the applier |
| `plan-current-p` takes the floating input | plan, cell and drag tests that call it | pass the empty list |
| `plan-tree` is a slot | a test that expects nil for a plan of an empty tree | expects the empty tree |
| `cell-remove-windows` edits only what changed | none expected to fail | a new test pins it |

No other existing test should need a new expectation. Two regressions guard
the refactors with no behaviour change: every existing plan fixture gives
the same entries after `evaluate` is rebuilt on `item-entries`, and with no
floats the raise list is today's order.

### Evidence for closure

| Claim | Evidence |
|---|---|
| REQ-016 criterion 1: a toggle keeps the window in its context | the toggle's WM tests and the first integration test |
| REQ-016 criterion 4: a float keeps a remembered box | the round-trip and resize tests (§ The toggle, § The plan) and the second integration test |
| No compiler warning (POL-001) | `just lint` |
| No test depends on a shipped default (POL-002, STD-001) | `just perturb`, every perturbation green, with the perturbed style setting the three new style values |
| Unit gate | `just gate` at the end of every phase |
| Both suites | `just test` and `just integration`, run in a fresh `nix develop` |
| The two shipped bindings | read at audit against the root keymap and `README.md`; no test (STD-001) |

