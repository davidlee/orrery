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
  fl[cell floating list] --> sf
  box[box-of window] --> sf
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
| `cell-remove-windows` (existing) | also drops floating entries for the windows | detach, reap |

`add-floating` is the one way a float enters a cell without having been a tile
there. `move-to-context` uses it when the window floats in the source and the
destination does not hold it: the destination gets a fresh `child` with the
source's marks, at the end of its list (see § Membership). The box needs no
carrying, since it is per window.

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

Through a cell: `cell-remove-windows` drops a floating window's entry;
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
therefore has the same gap and rings as a tile, and the box `(0 0 1 1)` gives
exactly the maximised placement.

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

`float-margin` is a new style value, default 32, with a row in
`scripts/perturb-defaults.lisp` (STD-001).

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

`replan` stores the shown plan, built as
`(show-zoom (show-floating (evaluate …) floating) …)`. `fresh-plan`, which
directional focus reads, becomes `(show-floating (evaluate …) floating)`: the
rule plan with floats and without zoom (DEC-137, DEC-181).

`plan-inputs` remains the only place the inputs are chosen. It gains the
floating input as a fourth value.

### Data flow

```mermaid
flowchart TB
  pi["plan-inputs: area, history, style, floating"]
  pi --> ev["evaluate tree area history style"]
  ev --> ie1["item-entries root (padded-area)"]
  ie1 --> p1["plan: tiles, containers, tree"]
  p1 --> sf["show-floating"]
  pi --> sf
  sf --> ft["floating-tile box area style<br/>scale → round → clamp"]
  ft --> ie2["item-entries window tile"]
  ie2 --> p2["rule plan: tiles + floats, floating recorded"]
  p2 --> sz["show-zoom"]
  sz --> p3["shown plan"]
```

### Tests this section owes

Pure, with plans and boxes as literals; each supplies its own style
(STD-001):

- a box `(0 0 1 1)` gives the placement a maximised window gets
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
- the same box in a smaller area gives a proportionally smaller placement
  (criterion 4 across an output resize)

