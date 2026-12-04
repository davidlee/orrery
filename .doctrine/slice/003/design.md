<!-- doctrine:section sec-1 -->
## Overview

This slice replaces orrery's spike layout with the arrangement model of
ADR-004, for one cell with a flat root. It is the first of two cuts
(IMP-007); IMP-009 adds nested containers.

**Current behaviour.** A layout is a function `(count area) → rects`
(`src/model/layout.lisp`), named by `*layout*`. `arrange` calls it over
`wm-windows` in arrival order, stores each rect on its window and proposes
the size. `render` sends each stored position. There is one layout,
`master-stack`, with a fixed half-and-half split. Nothing can be reordered,
resized or hidden.

**Target behaviour.**

- The arrangement is a stored *layout tree* of *containers*. Each container
  has a *rule*, a pure function that places its children.
- One pure evaluator turns the tree, the usable area and a focus history
  into a *plan*: one placement (rect and visibility) per window. The plan is
  the only geometry orrery publishes.
- Two pure functions turn the plan into lists of river requests. `arrange`
  and `render` only send them.
- Four rules ship: `share-h`, `share-v`, `master-stack` and `overlay`.
  Redefining a rule function at the REPL changes the next arrangement
  (REQ-001).
- New commands move focus in tree order, swap and promote windows, cycle
  the rule, and resize by moving one named edge (CON-001, DEC-017).
- A rule that fails, as a redefined one may, freezes the arrangement. It
  does not end the session.

```
                       pure model, L1                         WM layer, L2
        ┌──────────────────────────────────────────┐   ┌──────────────────────┐
edits ─►│ tree ──evaluate(area, history)──► plan   │   │ cell: tree + plan    │
        │                                    │     │   │                      │
        │         arrange-operations ◄───────┤     │──►│ arrange: send sizes  │
        │         render-operations  ◄───────┘     │   │ render:  send the    │
        └──────────────────────────────────────────┘   │   rest               │
                                                       └──────────┬───────────┘
                                                                  ▼ river
```

**Boundary.** river owns the surfaces, the scene and the frame timing. It
never reports where a window is; orrery authors every position. orrery owns
the tree, the rules and the plan. Layers are those of ADR-003: L1 is
`orrery.model` (pure), L2 `orrery.wm` (state and appliers), L5
`orrery.commands`.

**Not in this slice** (see the slice scope): nesting built by the WM,
directional focus and move, `run` and `grid`, a centred or right-hand
master, floating windows, contexts, several outputs, reserved space, gaps,
borders and pointer resize.

<!-- doctrine:section sec-2 -->
## Defined terms

One meaning each, used throughout. CHR-003 will lift this list into a
project glossary.

| term | meaning |
|---|---|
| window | A client's toplevel that river has announced. In L1 it is an opaque object compared with `eq`. |
| container | An inner element of the layout tree: a rule, params and an ordered list of children. ADR-004 says "node"; this design says "container" (PRD-001's word), because river's scene objects are also nodes. |
| child | One membership in a container: an item and its weight. |
| item | What a child holds: a container or a window. |
| leaf | A child whose item is a window. |
| weight | A positive rational on a child. Its meaning is relative to its siblings and is given by the container's rule. |
| layout tree, tree | The root container and everything below it. An immutable value. |
| rule | A function, named by a symbol, that places one container's children. |
| params | A container's property list of rule settings, such as `(:ratio 11/20)`. |
| rule traits | Metadata about a rule, stored on its symbol: axis, transparency, edge-move handler. |
| tile | The rect a rule gives a child, in exact rationals. |
| placement | A rect and a visibility flag. |
| plan | The evaluator's result: one placement per window in the tree, in tree order, with integer rects. |
| area | The rect the tree is evaluated against: the usable part of an output. |
| cell | One context on one output (ADR-005). It holds one tree and its latest plan. This slice has one cell. |
| seat | One keyboard-and-pointer set. Each has a focus history (DEC-008). |
| focused window | The head of a seat's focus history. One per seat. |
| active child | Per container: the child holding the most recently focused window inside it. Derived, never stored (ADR-004 §5). |
| edge | One side of a window's tile: `:left`, `:right`, `:top` or `:bottom`. |
| operation | One river request as data, such as `(:position w 10 20)`. |

<!-- doctrine:section sec-3 -->
## The tree and its edits

L1, `src/model/tree.lisp`; edge moves in `src/model/resize.lisp`. Decisions:
`inq-tree`, `inq-edits`, `inq-resize`.

### Values

```lisp
(defstruct (container (:constructor container (rule &key params children)))
  rule        ; a symbol naming the rule
  params      ; a plist
  children)   ; a list of child

(defstruct (child (:constructor child (item &optional (weight 1))))
  item        ; a container, or any other object: a window
  weight)     ; a positive rational
```

All slots are read-only. The constructors copy their list arguments
(children, params), so a caller's list is never shared. An edit builds new
values and shares the unchanged parts; an edit that changes nothing
returns its input.

- The weight is on the child because it belongs to the membership, not to
  the window. ADR-005 lets a window sit in several cells with a different
  weight in each.
- L1 may not see the WM's window struct (ADR-003). A leaf is any object
  that is not a `container`. Unit tests use symbols.
- Weights and numeric params are rationals. `tree-set-weight` and
  `tree-set-param` convert a float with `rational` on entry, so arithmetic
  stays exact afterwards. A weight that is not positive is an error.
- A tree prints as data at the REPL.

### Queries

| function | result |
|---|---|
| `(tree-windows tree)` | the windows, depth first, in order |
| `(tree-container-of tree window)` | the container holding `window`; the root when `window` is `nil` or absent |
| `(neighbour list item direction &key wrap)` | the item after (`:next`) or before (`:previous`) `item`, or `nil` |

### Edits

Each edit is `tree → tree` and ends in one `normalise` (ADR-004 §3).

| edit | effect |
|---|---|
| `(tree-insert tree window position)` | add `window` with weight 1 at `:first`, `:last` or `(:after other)` |
| `(tree-remove-windows tree windows)` | drop each, normalising once |
| `(tree-swap tree window direction)` | exchange with the `:next` or `:previous` sibling |
| `(tree-promote tree window)` | move it to first place in its container |
| `(tree-set-rule tree window rule)` | set the rule of the container holding `window` |
| `(tree-set-param tree window key value)` | set one param of that container |
| `(tree-set-weight tree window weight)` | set its weight |
| `(tree-move-edge tree window edge delta)` | resize; see below |

Rules common to all edits:

- **Addressing.** An edit names a window and acts on the container that
  holds it. In this slice that is always the root. For `tree-set-rule` and
  `tree-set-param`, `nil` means the root, so an empty tree can change rule.
- **Unknown window.** An edit that names a window not in the tree returns
  the tree unchanged. A key press can race with a window closing, so this
  is not an error.
- **At most once.** Inserting a window already in the tree returns the tree
  unchanged. `(:after other)` with `other` absent inserts at `:last`.
- **`tree-insert` and `:first`/`:last`** refer to the root. `(:after other)`
  inserts into the container holding `other`.
- **Weights on removal.** Other weights are untouched. Rules divide space
  in proportion to the weights present.
- **`tree-swap` does not wrap.** At the end of a container it returns the
  tree unchanged. The children exchange places and keep their own weights.
- **`tree-promote` on the first child** swaps it with the second, so
  pressing promote twice toggles the top two.
- **`tree-set-rule` keeps params and children.** Params are one plist
  shared by every rule the container is given; a rule ignores keys it does
  not know. A `:ratio` set under `master-stack` is therefore still there
  after cycling to `overlay` and back (REQ-008 criterion 2).

### `normalise`

`(normalise tree) → tree`, the full form of ADR-004 §4, applied bottom up:

1. Remove a child whose item is a container with no children.
2. Replace a child whose item is a container with exactly one child, and
   whose rule is transparent, by that one child's item. The replaced
   child's weight is kept: the weight belongs to the place in the parent.
3. Never remove or collapse the root.

`normalise` is idempotent. The WM builds only flat roots in this slice, so
in a session it changes nothing; it is exercised by unit and property
tests on nested trees, and IMP-009 relies on it.

### Resize: moving an edge

`(tree-move-edge tree window edge delta)` moves one edge of a window's
tile. It finds the container holding `window`, then calls the rule's
edge-move handler, or the default:

```lisp
(handler container child edge delta) → container
```

- `delta` is a fraction of the container's extent along the edge's
  direction of travel. Positive moves the edge outward (the window grows);
  negative moves it inward. The step is linear: the same number of pixels
  on every press.
- An edge lies between two children. Moving it shifts weight from one to
  the other and keeps their sum, so no other child moves.
- **Floor.** `*minimum-share*` (L1, default 1/20) is the smallest share of
  the container's extent a move may leave. The transfer is clamped so the
  shrinking side stops at the floor. A side already at or below it may
  grow or stay; a move that would shrink it does nothing.

One function defines the floor, and every handler goes through it:

```lisp
(clamp-transfer grower giver delta) → the delta actually applied
;; grower, giver: the two sides' shares of the extent
;; delta > 0 takes from the giver:  (min delta (max 0 (- giver floor)))
;; delta < 0 takes from the grower: (- (min (- delta) (max 0 (- grower floor))))
```

**Default handler**, from the rule's axis trait:

| axis | `:left` | `:right` | `:top` | `:bottom` |
|---|---|---|---|---|
| `:horizontal` | trade with previous sibling | trade with next sibling | nothing | nothing |
| `:vertical` | nothing | nothing | trade with previous | trade with next |
| none | nothing | nothing | nothing | nothing |

"Nothing" returns the container unchanged. It covers an edge with no
neighbour (the edge of the container) and an edge across the axis. With
nesting (IMP-009), "nothing" becomes "pass to the nearest ancestor that
has this edge"; the handler signature does not change.

The shared helper is `(trade-weight children grower giver delta)`. It
works over the list of children that share the extent, so `master-stack`
reuses it for its stack. It moves the weight that `clamp-transfer` allows.

A later pointer drag (deferred by DEC-017) calls the same edit with a
delta taken from the motion. QUE-006 holds the deferred question of a
symmetric resize.

<!-- doctrine:section sec-4 -->
## Rules

L1. Traits and `placement` in `src/model/rule.lisp`; the built-in rules in
`src/model/builtin-rules.lisp`. Decisions: `inq-rule`, `inq-rounding`.

### Form

A rule is a plain function named by a symbol (DEC-019):

```lisp
(rule children params rect active) → list of placement

(defstruct (placement (:constructor placement (rect &optional (visible-p t))))
  rect visible-p)
```

- `children` is the container's list of `child`, never empty: the
  evaluator does not call a rule for a container with no children.
- `rect` is the container's tile. `active` is its active child.
- The result has one placement per child, in order.
- A rule is pure: no state, no protocol, no reading of focus.
- The container stores the symbol and the evaluator calls through it each
  time, so a `defun` at the REPL takes effect on the next manage sequence
  (REQ-001).

### Exact arithmetic

Rules compute in exact rationals; they do not round. `rect` slots widen
from `integer` to `rational`. The evaluator rounds once, at each leaf
(§ Evaluator and plan). Two children that share an edge compute the same
rational for it, so they round alike and the partition is exact with no
remainder rule.

One helper does the division, in `src/model/geometry.lisp`, replacing
`split-evenly`:

```lisp
(split-weighted start length weights) → ((offset . size) ...)
;; offset_i = start + length × (sum of earlier weights) / (sum of all)
;; size_i   = length × weight_i / (sum of all)
```

### Traits

```lisp
(defstruct rule-traits
  (axis nil)             ; :horizontal, :vertical or nil
  (transparent-p nil)    ; a one-child container looks like the child alone
  (move-edge nil))       ; a function symbol, or nil for the default

(rule-traits 'share-h)                     ; reads the symbol's plist
(setf (rule-traits 'my-rule) (make-rule-traits :axis :horizontal))
```

- A symbol with no traits gets the defaults: no axis, not transparent,
  default edge-move. A bare `defun` is a working rule.
- Traits are per symbol and are read at each use, so they too can be
  changed at the REPL.
- `axis` is read by the default edge-move handler, and later by
  directional move (DEC-018). `transparent-p` is read by `normalise`.
- There is no `defrule` macro: a rule is not a special kind of definition.

### Built-in rules

| rule | placement | axis | transparent | edge-move |
|---|---|---|---|---|
| `share-h` | children side by side, widths by weight | `:horizontal` | yes | default |
| `share-v` | children top to bottom, heights by weight | `:vertical` | yes | default |
| `master-stack` | first child left, the rest stacked on the right | `:horizontal` | yes | `master-stack-move-edge` |
| `overlay` | every child gets the whole rect; only the active one is visible | none | no | `ignore-move-edge` |

`share-h` and `share-v` are two symbols over one function of an axis,
because a trait belongs to a symbol and the axis is a trait.

**`master-stack`.**

```
┌────────────┬───────────┐
│            │  child 1  │   master width = ratio × width
│  child 0   ├───────────┤   stack heights by weight (as share-v)
│  (master)  │  child 2  │   master's own weight is ignored
└────────────┴───────────┘
```

- Param `:ratio`, default 1/2: the master's share of the width.
- With one child, that child gets the whole rect.
- The master is on the left. A right-hand or centred master (the rest of
  REQ-009 criterion 1) is not in this slice; a `:side` param is the
  expected extension.
- `master-stack-move-edge`:

| child | edge | effect |
|---|---|---|
| master | `:right` | move the divider: the master takes from the stack |
| stack window | `:left` | move the divider: the stack takes from the master |
| stack window | `:top` | trade weight with the stack window above, if any |
| stack window | `:bottom` | trade weight with the stack window below, if any |
| any | other | nothing |

  The divider is an edge like any other. Its two sides are the master,
  with share `:ratio`, and the stack, with share 1 − `:ratio`. The new
  ratio is the old one plus or minus `(clamp-transfer …)` of those two
  shares, so the floor of § Resize holds here too. Example: with `:ratio`
  1/100, set at the REPL, shrinking the master does nothing and growing
  it works.

  With one child there is no stack and so no divider: every edge does
  nothing, and `:ratio` is not changed. The first stack window's `:top`
  has no neighbour: the master is beside it, not above.
- A `:ratio` outside 0 … 1 gives a negative width. The evaluation then
  fails as any invalid rule result does (§ Evaluator and plan).

**`overlay`.** `ignore-move-edge` returns the container unchanged, so
weights are not edited while they cannot be seen. Hidden children keep
the full rect (§ Evaluator and plan).

**Round trip.** Because `tree-set-rule` keeps params, children and
weights, cycling `master-stack → overlay → master-stack` returns the same
plan, including an adjusted `:ratio` and adjusted stack weights.

<!-- doctrine:section sec-5 -->
## Evaluator and plan

L1, `src/model/plan.lisp`. Decisions: `inq-plan`, `inq-overlay-focus`,
`inq-applier`, `inq-verify`, and the review dispositions in the slice
notes.

### Evaluation

```lisp
(evaluate tree area history) → plan
plan = ((window . placement) ...)       ; tree order; integer rects
(plan-placement plan window) → placement or nil
```

For a container with tile `rect` and inherited visibility `visible-p`:

1. No children: contribute nothing.
2. `active := (active-child container history)`.
3. Call the rule through its symbol. Signal `invalid-placements`, an
   error naming the rule, if the result is not one placement per child,
   or if a placement's rect cannot be sent (below).
4. For each child and its placement: the child is visible if the placement
   is and `visible-p` is. A container child is evaluated in the
   placement's rect. A window child goes through the leaf step.

**Rects that can be sent.** river's requests carry signed 32-bit integers
(`propose_dimensions`, `set_position`), and a size out of bounds is the
protocol error `invalid_dimensions`, which ends the session. A rule is
live code and may return anything, so the evaluator checks every
placement before the plan exists:

- `rect`'s width and height are non-negative by type, so a rule that
  computes a negative size fails inside the rule.
- `(sendable-rect-p rect)`, in `src/model/geometry.lisp`: after rounding,
  `x`, `y`, the width, the height and the two far edges each fit a signed
  32-bit integer. Step 3 signals when it is false.

Both failures happen inside `evaluate`, so `arrange` handles them like any
rule failure (§ Cell, manage sequence and appliers). Every operation made
from a plan can therefore be sent.

**Leaf step**, `(leaf-placement rect visible-p)`, the one place geometry is
finalised:

- Round the four edges `x`, `x + width`, `y`, `y + height` with `round`,
  and rebuild the rect from them.
- If the rounded width or height is zero, the placement is hidden. river
  reads a proposed zero as "the client decides" (`propose_dimensions`), so
  a zero-area tile must never be proposed.
- Gaps and borders are not in this slice. They will be subtracted here,
  after rounding, as integers, so every gap is the same width. river's
  position and dimensions "refer to the window content" and exclude
  borders (`set_borders`), so a border is subtracted like a gap. Rules
  never see either.

Properties:

- Every window in the tree has exactly one plan entry, visible or hidden.
- An empty tree gives an empty plan.
- Under `share-h` and `share-v`, the children's rounded rects exactly
  partition the container's rounded rect.
- Hidden windows keep their rects: an `overlay` child that is not active
  has the full rect, ready to be shown.

### Active child

`(active-child container history)`: the child that holds the first window
in `history` found anywhere inside the container; if there is none, the
first child; `nil` for a container with no children.

`history` is a list of windows, most recent first. The caller chooses
whose. In this slice it is the primary seat's (DEC-008's policy), and the
empty list when there is no seat.

Consequences, accepted:

- A second seat can hold keyboard focus on a window an `overlay` hides.
  Multi-seat policy is deferred (IMP-003, IMP-004); changing it means
  passing a different history.
- A container only considers its own windows, so a cell that is not on
  screen still has a well-defined active child. With contexts (IMP-003), a
  window in several cells becomes the most recent member of each when
  focused. DEC-008 expects the history's scope to become (seat, context),
  which removes that effect and stays in the caller.

### Operations

Two pure functions turn a plan into river requests as data. They follow
`binding-operations` (`src/model/reconcile.lisp`).

```lisp
(arrange-operations plan) → ((:propose window width height) ...)

(render-operations plan size-of focused)
  → ((:show window) (:position window x y) (:hide window) ... (:top window))
```

The applier contract, complete:

| plan entry | `arrange-operations` | `render-operations` |
|---|---|---|
| visible | `(:propose w width height)` | `(:show w)`, `(:position w x y)` |
| hidden, positive area (an inactive `overlay` child) | `(:propose w width height)` | `(:hide w)` |
| hidden, zero area | none | `(:hide w)` |

- **`:position`** is `(align rect width height)`, where `(size-of window)`
  returns the size the client reported. Per axis: a window smaller than
  its rect is centred; a larger one sits at the rect's origin and overlaps
  its neighbour (QUE-005). A window that has reported no size yet (zero)
  sits at the rect's origin. `align` is in `src/model/geometry.lisp`.
  It returns integers: the centring offset is `(floor difference 2)`, so
  an odd difference puts the spare pixel on the right or at the bottom.
- **`(:top focused)`** comes last, and only when `focused` has a visible
  entry in the plan. Overlap from an oversized client makes stacking
  visible, and river's order is undefined until the WM places a node; this
  keeps the focused window unobscured. The order of the rest is river's.
- **Every operation names a window in the plan.** An empty plan gives no
  operations from either function, `:top` included.
- A zero-area window can still hold keyboard focus. That is RSK-001,
  deferred. The resize floor keeps ordinary use away from the state but
  does not exclude it. Weights are shared by rules that divide different
  extents: a window at the floor of the stack under `master-stack` is at
  1/20 of the stack, which can be 1/200 of the width under `share-h`.
  Alternating resizes under the two rules shrink a share further each
  round, until it rounds to zero pixels.

<!-- doctrine:section sec-6 -->
## Cell, manage sequence and appliers

L2. Decisions: `inq-cell`, `inq-applier`.

### The cell

`src/wm/cell.lisp`:

```lisp
(defstruct cell
  (tree (container (first *rules*)))     ; the tree
  (plan '()))                            ; its latest evaluation

(current-cell &optional (wm *wm*)) → cell ; the only way code finds a cell
(edit-tree cell function)                ; tree := (funcall function tree)
(replan cell area history) → plan        ; evaluate and store the plan
```

- The cell holds two immutable values; readers get them through
  `cell-tree` and `cell-plan`. `edit-tree` is the only writer of the tree.
  The plan has two writers, both in `cell.lisp`: `replan` stores it (called
  by `arrange`), and `cell-remove-windows` (reap) empties it.
- `wm` gains one slot, `cell`. `*wm*` and `current-cell` live in `wm.lisp`
  beside the `wm` class. `current-cell` defaults to `*wm*`, for commands and
  the REPL, and signals an error naming `call-in-wm` when called off the
  WM's thread (`current-seat` shares the guard).
- With ADR-005's matrix, choosing the command cell (`current-cell`) and
  cleaning a closed window out of every cell that holds it are separate
  concerns; the second is IMP-025.
- `*rules*` (L2, documented): the rules `cycle-rule` steps through,
  initially `(master-stack share-h share-v overlay)`. Its first element is
  a new cell's root rule.
- `*new-window-position*` (L2, documented): `:after-focused` (default),
  `:first` or `:last`. This is where REQ-009 criterion 3 ("whether a new
  window becomes the master is configurable") lives.

### Authority

| question | answered by |
|---|---|
| Which windows exist? | `wm-windows`: river proxies, the new and closed flags, the observed size |
| Which windows are arranged here, and in what order? | the cell's tree |
| Where is each, and is it shown? | the cell's plan |
| Where does the next new window go? | the cell's hint, then `*new-window-position*` (added by SL-004) |

A window may exist and be in no tree (ADR-005). Nothing produces that in
this slice, but no code may assume the two sets are equal. The window
struct loses its `rect` slot. Its `width` and `height` stay: they record
what the client took, an observation (QUE-005).

### The manage sequence

```
manage:  run mailbox work, contained        (commands edit the tree here)
         reap closed windows                empty plan; tree-remove-windows; forget in every seat
         adopt new windows                  tree-insert; focus; set tiled
         reconcile bindings
         reap removed seats
         arrange                            evaluate; store plan; send sizes
         send focus
```

**Reap**, when any window is closed, runs in this order:

1. `(cell-remove-windows cell closed)`: empty the stored plan, and remove
   the closed windows from the tree in one edit.
2. Forget each in every seat's history, and destroy its proxies, as now.

The plan is emptied before the first proxy is destroyed, so that this
invariant holds at every exit from the manage sequence: **the stored plan
names only windows whose proxies are live.** `render` sends requests to
every window the plan names, and a request to a destroyed proxy is an
error. The steps after reap can fail before `arrange` runs. Example: a
keymap variable set to a non-keymap at the REPL makes
`reconcile-bindings` signal. `manage_finish` is still sent, river starts a
render sequence, and `render` finds an empty plan and sends nothing.

The plan is not emptied at the start of every manage sequence, because a
command may read the last plan (directional focus, DEC-018, will).
Amended by SL-004 (DEC-032): focus and group evaluate a fresh plan when
they run; `render` is the stored plan's only production reader.

**Adopt** inserts each new window at the position given by the pure
function `(policy-position policy focused)` (L1, `tree.lisp`):

| `*new-window-position*` | position |
|---|---|
| `:first`, `:last` | itself |
| `:after-focused` | `(:after focused)`, or `:last` when nothing is focused |

`focused` is the primary seat's focus, read before the new window takes
it. Several windows adopted in one sequence therefore land one after
another.

**Arrange**:

```
plan := empty
when there is an area:
  try   plan := (evaluate tree area history)
  on any error: warn, naming the condition; the plan stays empty
send each of (arrange-operations plan)
```

- The plan is emptied first, so a failed evaluation leaves no plan. The
  previous plan may no longer match the tree, and `render` would go on
  sending it.
- A failure is contained as a warning, as mailbox work is
  (`run-contained`), so `send-focus` still runs. The warning repeats on
  each manage sequence until the rule is fixed.
- After a failure the screen stays as river last had it: nothing is
  resized, moved, shown or hidden. A new window appears unplaced. Fixing
  the rule and calling `refresh` recovers. `refresh` sends `manage_dirty`,
  and river answers with a manage sequence.
- `wm-area` stays the one function that computes the usable area: today
  the first sized output's whole rect. Reserved space for a bar (REQ-019)
  later subtracts there; the tree, rules and plan are not involved.

### The appliers

`arrange` and `render` hold no decisions (ADR-003). Each maps operations
to requests:

| operation | request | legal in |
|---|---|---|
| `(:propose w width height)` | `river_window_v1.propose_dimensions` | manage only |
| `(:show w)`, `(:hide w)` | `river_window_v1.show`, `.hide` | manage or render |
| `(:position w x y)` | `river_node_v1.set_position` | manage or render |
| `(:top w)` | `river_node_v1.place_top` | manage or render |

`render` sends `(render-operations plan size-of focused)` for the stored
plan on every render sequence, with no memory of what it last sent:
`hide` and `show` have "no effect" when the window is already in that
state (protocol XML). `size-of` reads `window-width` and `window-height`;
`focused` is the primary seat's focus.

The plan is stored, not recomputed in `render`, so positions always match
the sizes proposed in the manage sequence before, even if a rule was
redefined in between.

<!-- doctrine:section sec-7 -->
## Commands

L5, `src/commands/commands.lisp`. Decision: `inq-commands`.

A command acts on the current seat's focused window in the current cell.
With no focused window it does nothing, except the rule commands, which
then act on the root. Each tree change is one `edit-tree` call around one
L1 edit.

| command | does | default key |
|---|---|---|
| `focus-next`, `focus-previous` | focus the next or previous of `tree-windows`, wrapping | `Super+Right`, `Super+Left` |
| `focus-last` | focus the window focused before this one (was `focus-previous`) | `Super+Tab` |
| `swap-next`, `swap-previous` | `tree-swap`; no wrap | `Super+Shift+Right`, `Super+Shift+Left` |
| `promote` | `tree-promote` | `Super+Shift+Return` |
| `cycle-rule` | `set-rule` with the rule after the container's in `*rules*`, wrapping; the first if it is not listed | `Super+w` |
| `grow-left`, `grow-right`, `grow-up`, `grow-down` | `(move-edge edge *resize-step*)` | `Super+Ctrl+` arrow |
| `shrink-left`, `shrink-right`, `shrink-up`, `shrink-down` | `(move-edge edge (- *resize-step*))` | `Super+Ctrl+Shift+` arrow |

`spawn-terminal` and `close-window` are unchanged.

- **Functions with arguments.** `(set-rule rule)` and
  `(move-edge edge delta)` are ordinary exported functions, for the REPL
  and for custom bindings through a lambda. Only a keymap target must be
  callable with no arguments. IMP-019 covers targets that carry arguments;
  the eight resize commands could then become bindings of `move-edge`.
- **`*resize-step*`** (L5, documented), default 1/20. A compounding or
  pixel-exact step differs only in how a command computes `delta`.
- **Monocle cycling.** Under `overlay`, `focus-next` focuses the next
  child. It becomes the active child, so the plan evaluated later in the
  same manage sequence shows it (REQ-010).
- **`up` and `down`** name the `:top` and `:bottom` edges.
- **Keys.** Arrows for anything directional. The user expects the focus
  and swap keys to move when directional focus (DEC-018) arrives, and the
  resize keys to move into a mode.
- **Threading**, unchanged from SL-002: a command runs on the WM thread,
  from a key press or through `(call-in-wm #'command)`. The header of
  `commands.lisp` says so once; `current-cell` and `current-seat` signal
  off the WM's thread. A press is always followed by a manage
  sequence, and `call-in-wm` work runs at the start of one, so an edit is
  arranged in the same sequence.

<!-- doctrine:section sec-8 -->
## Verification

The pure model carries the coverage. Integration tests are kept to what
no unit test can show (user direction, `inq-verify`).

### Unit tests (`orrery/tests`, suite `:unit`)

| file | covers |
|---|---|
| `t/geometry.lisp` | `split-weighted` (sizes sum to the length; offsets chain exactly), `align` (smaller, equal, larger, unknown size, per axis; an odd difference gives integers, spare pixel right or bottom); `sendable-rect-p` at both ends of the 32-bit range, for position, size and far edge |
| `t/tree.lisp` | each edit, including: unknown window, duplicate insert, `(:after absent)`, swap at the ends, promote on the first child, set-rule keeps params and weights, float weights become rationals, non-positive weight is an error; `normalise` on nested trees (prune, collapse keeps the place's weight, root kept, non-transparent single child kept); the `policy-position` table |
| `t/rules.lisp` | each rule on one, two and several children; `master-stack` with one child and with a non-default `:ratio`; `overlay` shows only the active child; traits defaults for an untraited symbol; default edge-move per axis and edge; `master-stack-move-edge` table; `clamp-transfer` (stops at the floor in each direction; a side at or below it may grow, is never shrunk); the same two boundaries on the `master-stack` divider, with a `:ratio` below the floor and one above 1 − floor; one child: every edge does nothing and `:ratio` is unchanged; `ignore-move-edge`. `share-h` and `share-v` cases are stated once over an axis table |
| `t/plan.lisp` | `evaluate` on flat and nested trees; visibility passes down; hidden windows keep rects; zero-area leaf is hidden; wrong placement count signals `invalid-placements` naming the rule, and so does a rule returning a width of 2³¹; a rule computing a negative size signals; `active-child` (history hit, nested hit, fallback, empty); a rule redefined through its symbol changes the plan; a round trip `master-stack → overlay → master-stack` with a non-default `:ratio` and stack weights returns the same plan; `arrange-operations` and `render-operations` per row of the applier contract; `:top` only for a visible planned window; an empty plan gives no operations |
| `t/cell.lisp` | `edit-tree`; `replan`; `cell-remove-windows` empties the plan and removes the windows from the tree; adopt as a tree edit without a proxy; the render applier's recorded requests |
| `t/commands.lisp` | the commands against a hand-built WM; the default keymap binds commands, every resize one among them |
| `t/lists.lisp` | the list helpers (`neighbour`, `swap-members`, `same-members-p`, `params-with`) |
| `t/seat.lisp` | `focus-last` replaces `focus-previous`; `focus-next` and `focus-previous` wrap in tree order; `seat-focus` of NIL |

Shared test support: `t/fixtures.lisp` (loaded first) builds WMs by hand
(`make-test-wm`, `sized-output`, `run-command`); `t/tree-literal.lisp`
holds the tree and plan literals and shared test macros.

**Property tests**, FiveAM's `for-all` under a fixed random state
(`inq-proptest`), in `t/properties.lisp`:

- `normalise` is idempotent on random nested trees.
- After any random sequence of edits, every window inserted and not
  removed appears exactly once in the tree.
- `evaluate` gives exactly one plan entry per tree window.
- Under `share-h` and `share-v`, the children's rects exactly partition the
  container's rect, for random weights and areas.
- An edge move never changes the sum of the two traded weights, and never
  takes a side from above the floor to below it.

No shrinking: trees are small and print as data. If that proves costly,
add `check-it` or `cl-quickcheck` to the flake.

### Integration tests (`orrery/integration`, `t/arrangement.lisp`)

Headless river with `foot` clients. Each has a reason a unit test cannot
give:

1. **Sizes reach clients.** The sizes clients report equal the plan's.
   Only river can show a proposal was sent and taken.
2. **`overlay` and back.** Cycle the root to `overlay` and back with a
   non-default `:ratio`. Under `overlay` every window reports the size of
   the whole area, which differs from each earlier size: hidden windows
   are proposed sizes too. Afterwards the reported sizes return to the
   earlier ones, and the connection survives `hide` and `show`.
3. **Live redefinition** (REQ-001, replacing the spike's EVD-001 test).
   The test thread redefines a rule function, calls `refresh`, and the
   reported sizes change. Between the redefinition and the changed sizes,
   `refresh` is the only thing the test does that can cause a manage
   sequence (see the passive observer below).
4. **Close with a failing rule.** Start with a published plan that
   contains a window W. Give the root a rule that fails only when it sees
   one child fewer. Close W. Then, in the WM: W is gone from the tree, the
   stored plan is empty, and the WM has not finished. Redefine the rule to
   work, call `refresh`, and the sizes settle; this last leg is observed
   passively, as in test 3. The rule must fail in the same manage
   sequence that reaps W; a rule that failed earlier would pass on
   connection survival alone.
5. **Close with a failure before `arrange`.** Start with a published plan
   that contains W. Set the seat's keymap variable to a non-keymap, so
   `reconcile-bindings` signals in every manage sequence, and have the
   test skip each such error as a user at the debugger would (the
   `skip-event` restart). Close W. Then: the stored plan does not name W,
   the only errors skipped are the injected one, and the WM has not
   finished. Restore the keymap, call `refresh`, and the sizes settle.
   Without the emptying in reap, the next render sequence sends to W's
   destroyed proxy.

### Human check (recorded in the slice notes)

No test can observe that river drew a window where it was told, or hid
it: the protocol reports sizes only. In a nested river session
(`just nested`), with three terminals: each rule looks right; each edge
move moves the named edge; an oversized client (a terminal's cell grid is
enough) is aligned and the focused window is on top.

`overlay` needs a check that fails when `hide` or `show` is not sent. An
opaque window on top covers the others whether they are hidden or not.
So use terminals with a translucent background (foot's `alpha` colour
option): under `overlay` only the wallpaper shows through the one visible
terminal, never another terminal's text; `focus-next` shows the next
terminal; cycling back to `master-stack` shows all three again.

### Test helpers

Goals are set here; the plan leaves room to find or write them, and the
details are settled during implementation (user direction).

- **A tree literal** for tests, so a nested tree with weights reads at a
  glance.
- **A plan literal and comparison** that reports the first differing
  window, with a short form for a rect and for hidden.
- **Generators** for a random tree, area and edit sequence, with one
  macro that fixes the random state.
- **An operations matcher** that ignores order where order is not part of
  the contract (`:top` last is).
- **Integration:** wait until reported sizes equal the stored plan's;
  spawn N windows and wait for adoption; redefine a rule for the extent of
  a test and restore it. `t/headless.lisp` already has `with-session`,
  `in-wm` and `wait-for`; extend, do not duplicate.
- **A passive size observer.** `in-wm` is `call-in-wm`, which sends
  `manage_dirty`: the same request as `refresh`. A test that polls sizes
  through `in-wm` re-arranges the windows itself, and would pass with
  `refresh` removed. Tests 3 and 4 therefore need an observer that reads
  the sizes river reports without asking for a manage sequence, for
  example one that records each `dimensions` event as it arrives. The
  sizes to expect are computed before the step under test.
- **A settled read**, `in-wm-settled`: `in-wm` asks for its own manage
  sequence, which arranges after the thunk, so a read through it can race
  the window that follows a change (RV-007 F-4). `in-wm-settled` reads
  once that sequence has finished.
- **Skipping WM-thread errors**, for test 5: a way to invoke `skip-event`
  on an error in the WM thread and record the condition.

### Gates

`just test`, `just lint` (zero warnings, POL-001, with the layer check)
and `just integration`. The pi workers' sandbox cannot run integration
(memory: sandbox lacks the dev environment).

<!-- doctrine:section sec-9 -->
## Code impact

| Path | Change |
|---|---|
| `src/model/geometry.lisp` | `rect` slots become `rational`; `split-evenly` replaced by `split-weighted`; add `align`, `sendable-rect-p` |
| `src/model/layout.lisp` | removed (`*layout*`, the count-and-area `master-stack`) |
| `src/model/rule.lisp` | new: `placement`, `rule-traits` and its accessor |
| `src/model/lists.lisp` | new: list helpers (`neighbour`, `swap-members`, `same-members-p`, `params-with`) |
| `src/model/tree.lisp` | new: `container`, `child`, queries, edits, `normalise`, `policy-position` |
| `src/model/builtin-rules.lisp` | new: `share-h`, `share-v`, `master-stack`, `overlay`, their traits |
| `src/model/resize.lisp` | new: `tree-move-edge`, `default-move-edge`, `master-stack-move-edge`, `ignore-move-edge`, `clamp-transfer`, `trade-weight`, `*minimum-share*` |
| `src/model/reconcile.lisp` | `binding-plan` renamed `binding-operations` |
| `src/model/plan.lisp` | new: `active-child`, `evaluate`, `leaf-placement`, `plan-placement`, `invalid-placements`, `arrange-operations`, `render-operations` |
| `src/wm/cell.lisp` | new: `cell`, `edit-tree`, `replan`, `cell-remove-windows`, `*rules*`, `*new-window-position*` |
| `src/wm/wm.lisp` | `window` loses `rect`; `wm` gains `cell`; `*wm*`, `current-cell` and the WM-thread guard; reap and adopt edit the tree; `arrange` and `render` become operation appliers |
| `src/wm/seat.lisp` | focus history read only here; `seat-focus` accepts NIL |
| `src/wm/bindings.lisp` | follows `binding-operations` |
| `src/commands/commands.lisp` | `focus-previous` renamed `focus-last`; new commands, `set-rule`, `cycle-rule`, `move-edge`, `*resize-step*`; default keymap |
| `src/packages.lisp` | exports follow, test hooks in marked sections; `*layout*`, `split-evenly`, `window-rect` leave the facade; the rule-author readers join it |
| `orrery.asd` | model components `lists`, `rule`, `tree`, `builtin-rules`, `resize`, `plan` replace `layout`; wm gains `cell`; test files below |
| `t/layout.lisp`, `t/spike.lisp` | removed |
| `t/geometry.lisp`, `t/tree.lisp`, `t/rules.lisp`, `t/plan.lisp`, `t/properties.lisp`, `t/cell.lisp`, `t/commands.lisp`, `t/lists.lisp` | new unit tests |
| `t/fixtures.lisp`, `t/tree-literal.lisp` | new: shared WM fixtures; tree and plan literals and test macros |
| `t/reconcile.lisp`, `t/bindings.lisp`, `t/shutdown.lisp` | follow renames and the fixtures |
| `t/arrangement.lisp` | new integration tests |
| `t/seat.lisp` | `focus-last`; tree-order focus |
| `t/layers.lisp` | the facade export list |
| `t/headless.lisp` | helpers |
| `README.md`, `.doctrine/project-orientation.md` | the layout sections and file map follow the new model |

Unchanged: `src/river/river.lisp`, `src/session/`, `vendor/`, `justfile`,
`flake.nix`.

Load order in `orrery.model`: `lists`, `geometry`, `rule`, `tree`,
`builtin-rules`, `resize`, `plan`. `tree` needs traits (for `normalise`);
the built-in rules need the tree's structs and name their edge-move
handlers only as symbols; `resize` comes after both.

### Governance

Binding and followed: ADR-002 (edits run on the WM thread, in a manage
sequence), ADR-003 (decisions in L1, appliers thin), ADR-004, ADR-005,
POL-001, DEC-008, DEC-009, DEC-017, DEC-019, QUE-005, CON-001.

Text this design makes stale. By user decision these are revised at
reconciliation, not now:

- ADR-004, CPT-002, CPT-003: "node" → "container"; the rule's Lisp
  signature, the traits and the rounding rule; the note that
  client-refused sizes are unsettled (QUE-005 answered it).
- DEC-017: key resize is an edge move; cite CON-001.
- DEC-011: the default keymap grows.
- DEC-008: the active child reads the primary seat's history.
- IMP-007: its open inputs are settled.
- REQ-009: criterion 3 is met by `*new-window-position*`; criterion 1 is
  met for a left master only.

### Open items carried into planning

- SL-002 closed on 2026-12-04 without changing `src/` after this design
  read it, so § Cell and § Commands stand.
- How much of adopt can be unit-tested without a river proxy depends on
  SL-002's fixtures. Reap's proxy destruction is covered by integration
  tests 4 and 5.
- Follow-ups raised here: CHR-003 (glossary), IMP-018 (cycle weight),
  IMP-019 (keymap targets with arguments), RSK-001 (zero-area focus),
  QUE-006 (symmetric resize).

