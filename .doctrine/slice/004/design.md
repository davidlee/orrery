<!-- doctrine:section sec-1 -->
## Overview

This slice lets the user build and cross nested containers. It is the
second cut of ADR-004 (IMP-009); SL-003 was the first.

**Current behaviour.** The tree type, the evaluator and `normalise` are
recursive, but no edit creates or crosses a container, so a session only
ever holds a flat root. The arrow keys move focus and swap in tree order.
An edge resize acts only inside the focused window's container. A tree
edit given `nil` for its window silently acts on the root.

**Target behaviour.**

- **Directional focus.** `Super+arrow` focuses the nearest visible window
  on that side, by geometry (DEC-018, DEC-027).
- **Directional move.** `Super+Shift+arrow` moves the focused window one
  step that way: within its container, else into a neighbouring
  container, else out beside the container it was in (DEC-024). The
  container's rule says what "that way" means (DEC-022).
- **Split.** `Super+Alt+arrow` leaves a one-shot *insertion hint* on the
  focused window. The next new window lands on that side of it, in a new
  container when one is needed (DEC-025).
- **Group.** `Super+Alt+Shift+arrow` puts the focused window and its
  neighbour on that side into a new container (DEC-026).
- **Resize climbs.** An edge that the window's own container does not
  have passes to the nearest ancestor that has it (DEC-028).
- **The root's rule** has its own command, `cycle-root-rule` (DEC-029).
- **Edits name their target.** `:root` or a window; `nil` is an error
  (DEC-020, fulfilling IMP-021).

```
before (SL-003)            after (this slice)
root: share-h              root: share-h
 ├─ a                       ├─ a
 ├─ b                       ├─ (overlay)          ← made by group, then cycle-rule
 └─ c                       │   ├─ b
                            │   └─ c
                            └─ d                  ← placed by an insertion hint
```

**How it is built.** Three pieces of layer 1 carry the slice. The rest
is commands and tests.

```mermaid
flowchart LR
  subgraph L5[L5 commands]
    focus[focus-*]
    move[move-*]
    split[split-*]
    group[group-*]
    grow[grow-* / shrink-*]
  end
  subgraph L2[L2 cell and WM]
    hint[cell hint]
    fresh[fresh-plan]
    adopt[adopt]
  end
  subgraph L1[L1 pure model]
    lineage[lineage and replant]
    handlers[rule handlers:<br/>step, beside, entry, move-edge]
    neighbour[plan-neighbour]
    insert[tree-insert]
    tmove[tree-move]
    tgroup[tree-group]
    tedge[tree-move-edge]
  end
  focus --> fresh --> neighbour
  group --> fresh
  group --> tgroup
  move --> tmove
  split --> hint --> adopt --> insert
  grow --> tedge
  tmove --> handlers
  insert --> handlers
  tedge --> handlers
  tmove --> lineage
  insert --> lineage
  tgroup --> lineage
  tedge --> lineage
```

- **The lineage** is a window's chain of ancestors, with one function
  that rebuilds the tree along it (DEC-023). Every edit that reaches a
  container goes through it.
- **Rule handlers** answer what a side means inside one container. A rule
  already has an edge-move handler; it gains three direction handlers.
  The generic edits ask and never look at a rule's geometry (DEC-022).
- **`plan-neighbour`** is the one geometric question: which visible
  window is nearest on a side. Focus and group ask it of a plan that is
  evaluated when the command runs (DEC-032).

**Boundary.** Unchanged from SL-003: river owns surfaces and frame
timing; orrery owns the tree, the rules and the plan. All new decisions
are pure functions in `orrery.model` (L1, ADR-003). `orrery.wm` (L2)
gains one cell slot and one plan function. `orrery.commands` (L5) gains
the commands. The river adapters and the session layer do not change.

**Not in this slice** (see the slice scope): drawing anything (hint
markers, tab bars, borders), a container selection (IDE-004), a swap
cursor (IDE-002), swapping across containers (IMP-028), panes with a
capacity (IDE-003), contexts, several outputs, floating windows.

<!-- doctrine:section sec-10 -->
## Defined terms

SL-003's terms stand (window, container, child, item, weight, tree, rule,
params, rule traits, tile, placement, plan, area, cell, seat, focused
window, active child, edge). This slice adds:

| term | meaning |
|---|---|
| side | One of `:left`, `:right`, `:top`, `:bottom`. One vocabulary for an edge of a tile, a direction of travel and the side of a hint. Command names say `up` and `down` for `:top` and `:bottom`. |
| target | What a container-level edit names: `:root`, or a window, meaning the container that holds it. `:root` is reserved and is never a window. |
| lineage | A window's position in a tree: the list `(window parent … root)`, innermost first. |
| sibling | Another child of the same container. |
| position | Where a child goes. Two levels: a *tree position* names windows and is given to `tree-insert`; a *container position* names children of one container and is what a handler answers. |
| handler | A function a rule names in its traits to answer one question about one container. Four questions: move-edge, step, beside, entry. |
| step | A move that stays inside the window's container. |
| enter | A move into a sibling container. |
| climb | Going up the lineage one ancestor at a time until one answers. Directional move and edge resize both climb. |
| insertion hint, hint | `(target side)`: a pending request that the next new window land on that side of the target window. Cell state. |
| group | A new container made around windows already in the tree. |
| anchor | The member of a group whose place the group takes. |
| inputs | The keyword arguments a command passes down to the direction handlers: today `:history` and `:entry-position`. |
| entry position | The policy for where a window lands in a container that has no order along its direction of travel: `:after-recent` or `:last`. |
| fresh plan | A plan evaluated when a command runs. It is not stored and nothing is sent. |
| canonical form | A tree in which no container is empty and no transparent container has exactly one child, the root excepted (ADR-004 §4). `normalise` produces it. |

<!-- doctrine:section sec-11 -->
## The tree: targets, lineage and positions

L1, `src/model/tree.lisp`. Decisions: DEC-020, DEC-023. The values
(`container`, `child`) and `normalise` do not change.

### The lineage

```lisp
(lineage tree window) → (window parent … root), or nil when WINDOW is absent
(replant lineage new) → the root, with the lineage's first item replaced by NEW
```

```
tree:     root(share-h)            (lineage tree 'c)
           ├─ a                      → (c  column  root)
           └─ column(share-v)
               ├─ b                any tail is a lineage too:
               └─ c                  (column root) is the column's
```

- Each adjacent pair is an item and the container that holds it. The
  child struct for the pair is `(find-child (container-children parent)
  item)`. That pair is what a handler is asked about.
- `replant` rebuilds only the containers on the lineage. Each keeps its
  rule and params, and its child keeps its weight in the parent. Every
  subtree off the lineage is shared. When `new` is the item it replaces,
  the result is the input root (`eq`).
- An edit of a container is `replant` on the tail that starts at that
  container. Removing a window is such an edit of its parent. There is no
  separate "remove" form of `replant`.
- An edit that touches two containers is steps on values: take the
  window out of one container, put it in the other. `normalise` runs
  once, at the end, so no step sees a half-collapsed tree and a window
  found before a step is found again after it.
- The lookup relies on each item occurring once in the tree. REQ-025
  criterion 4 requires that of windows; containers are fresh structs.

`update-container-of` and `update-child` are removed. The lineage is the
only traversal that edits use.

### Targets

A container-level edit names a target, resolved in one place (DEC-020):

```lisp
(tree-container-of tree target) → container or nil
```

| target | resolves to | the edit returns |
|---|---|---|
| `:root` | the root | the edited tree |
| a window in the tree | the container holding it | the edited tree |
| a window not in the tree | `nil` | its input, `eq` |
| `nil` | a type error | a type error |

- Container-level edits: `tree-set-rule`, `tree-set-param`.
- Window-level edits (`tree-swap`, `tree-promote`, `tree-set-weight`,
  `tree-move-edge`, `tree-move`, `tree-group`) take a window. `nil` is a
  type error; an absent window leaves the tree unchanged.
- Internally the resolver returns the container's lineage, so
  `edit-container` is "resolve, apply, `replant`, `normalise`".
  `tree-container-of` is its first element.
- An absent window is a legitimate state (a key press can race a close;
  later, floating windows and other cells). `nil` is never a window, so
  it is a caller's mistake.

### Positions

Two levels, so that handlers never search the tree and callers never
handle child structs.

**Container positions** name children of one container. Handlers answer
with them (§ Rules and direction).

| position | meaning |
|---|---|
| `:first`, `:last` | at that end of the children |
| `(:before c)`, `(:after c)` | next to the child `c` |
| `(:swap c)` | exchange places with the child `c`; only for a child that is already a member |

Two list functions apply them, and nothing else builds a children list
from a position:

```lisp
(place-child children new position) → children   ; NEW is not a member
(move-child children child position) → children  ; CHILD is a member; it keeps its weight
```

**Tree positions** name windows. `tree-insert` takes them:

| position | meaning |
|---|---|
| `:first`, `:last` | at that end of the root |
| `(:before w)`, `(:after w)` | next to `w`, in the container holding `w` |
| `(:beside target side)` | on that side of `target`; may make a container (§ Making containers) |

`(:before w)` is new, for symmetry with handler answers. A position that
names a window not in the tree places at `:last`, as `(:after absent)`
does today. An inserted window always has weight 1.

### Edits after this slice

Each is `tree → tree`, ends in one `normalise`, and returns its input
when it changes nothing.

| edit | names | change in this slice |
|---|---|---|
| `(tree-insert tree window position)` | a tree position | `(:before w)`, `(:beside target side)` |
| `(tree-remove-windows tree windows)` | windows | none |
| `(tree-swap tree window direction)` | a window | `nil` is a type error |
| `(tree-promote tree window)` | a window | `nil` is a type error |
| `(tree-set-weight tree window weight)` | a window | `nil` is a type error |
| `(tree-set-rule tree target rule)` | a target | `:root` replaces `nil` |
| `(tree-set-param tree target key value)` | a target | `:root` replaces `nil` |
| `(tree-move-edge tree window edge delta)` | a window | climbs (§ Resize) |
| `(tree-move tree window side &rest inputs)` | a window | new (§ Directional move) |
| `(tree-group tree anchor members rule)` | windows | new (§ Making containers) |

`tree-swap` and `tree-promote` reorder within the window's own container
at any depth. That is their existing code; this slice adds tests on
nested trees and changes nothing else (DEC-029).

<!-- doctrine:section sec-12 -->
## Rules and direction

L1. Traits in `src/model/rule.lisp`; the default and `master-stack`
direction handlers in the new `src/model/direction.lisp`; edge-move
handlers stay in `src/model/resize.lisp`. Decisions: DEC-021, DEC-022,
DEC-024 (handler contract), DEC-028.

A rule's placement function says where children go. It does not say
which child is "to the right" of another, and for `overlay` nothing
could: tab order is not geometry. So a rule answers questions about
sides through handlers, as it already answers edge moves (DEC-022).

### Traits

```lisp
(defstruct rule-traits
  (axis nil)             ; :horizontal, :vertical or nil
  (transparent-p nil)
  (move-edge nil)        ; the four handler slots: a function name,
  (step nil)             ;   or nil for the default
  (beside nil)
  (entry nil))

(rule-axis rule) → the axis trait of the symbol RULE
(rule-handler rule question) → a function name
  ;; QUESTION is :move-edge, :step, :beside or :entry.
  ;; The trait slot when set, else default-move-edge, default-step,
  ;; default-beside, default-entry.
(axis-step axis side) → :previous, :next or nil
  ;; Which neighbour SIDE means along AXIS; nil across it or without one.
  ;; (Today's edge-direction in resize.lisp, renamed and moved here.)
```

- **Three direction slots, not one handler with a question argument.**
  The questions have different signatures and independent defaults. A
  rule can then override one and inherit two. `rule-handler` is still
  one lookup for all four slots; it replaces `move-edge-handler`.
- Handlers are named by symbol and called through it, like rules. A
  handler redefined at the REPL takes effect on the next call, and
  `rule.lisp` needs no handler to be loaded before it.
- **The axis has one source** (DEC-021). `share-h` and `share-v` place by
  `(rule-axis 'share-h)` and `(rule-axis 'share-v)`; the default handlers
  read the same trait. Changing the trait at the REPL changes placement
  and every direction answer together. A share rule whose axis trait is
  `nil` signals inside the rule, and the evaluator contains it like any
  rule failure.

### The four questions

Every handler takes the container and answers for that container only.
`child` is a child struct of it. `side` is a side.

| question | signature | answers |
|---|---|---|
| move-edge | `(container child edge delta)` | a container: the edge is mine (the same container when it cannot move); `nil`: not my edge |
| step | `(container child side &rest inputs)` | where `child` goes one step towards `side`: `(:swap s)`, `(:before s)`, `(:after s)`; `nil`: no step here |
| beside | `(container child side &rest inputs)` | where a newcomer sits to be on `side` of `child`: `(:before child)`, `(:after child)`; `nil`: this container has no such place |
| entry | `(container side &rest inputs)` | where a newcomer travelling towards `side` lands: `:first`, `:last`, `(:before x)`, `(:after x)`; never `nil` |

- `nil` means "not in this container" in all of the first three. The
  caller then climbs (§ Directional move, § Resize).
- `(:swap s)` and `(:before s)` / `(:after s)` can give the same tree.
  The form records whether the rule meant an exchange or a movement, for
  a later animation (DEC-024).
- **A handler never tests whether a sibling is a container.** If a step
  answer names a sibling that is a container, the caller enters it. That
  rule is generic (DEC-024).
- **Inputs.** Direction handlers are declared `&rest inputs &key
  &allow-other-keys`. A caller passes what it has; a handler passes the
  whole list on to helpers. An input can be added without changing any
  handler. Today's inputs:

  | key | value | given by |
  |---|---|---|
  | `:history` | windows, most recent first | the move command: the invoking seat's focus history |
  | `:entry-position` | `:after-recent` or `:last` | the move command: `*entry-position*` |

  `tree-insert` asks `beside` for a hint and passes no inputs.
- L1 reads no special variable for a policy, and no policy is stored in
  the tree. A policy enters as an input (DEC-024).

One helper reads the two inputs, so their meaning is in one place:

```lisp
(entry-anchor children &key history (entry-position :after-recent)
              &allow-other-keys) → a child of CHILDREN
;; :after-recent  the child holding the most recently focused window
;;                in HISTORY, else the first child
;; :last          the last child
```

It uses `most-recent-child` (`plan.lisp`), which `active-child` already
uses, so "most recently focused child" has one definition.

### Default answers

For a rule that sets no direction slot. `along` is `(axis-step axis
side)` for a rule with an axis. For a rule with no axis, `order` is
`:next` for `:right` and `:bottom`, `:previous` for `:left` and `:top`
(DEC-018's fallback).

| question | rule with an axis (`share-h`, `share-v`) | rule with no axis (`overlay`, an untraited rule) |
|---|---|---|
| step | the `along` neighbour `s`: `(:after s)` going `:next`, `(:before s)` going `:previous`. `nil` across the axis or at an end. | the same, by `order`. `nil` at either end. |
| beside | along the axis: `(:after child)` for `:next`, `(:before child)` for `:previous`. `nil` across it. | `nil` on every side. |
| entry | travelling along the axis: the near end, `:first` going `:next`, `:last` going `:previous`. Across it: `(:after (entry-anchor …))`. | `(:after (entry-anchor …))` |
| move-edge | trade weight with the `along` neighbour. `nil` across the axis or at an end. | `nil` |

Consequences for `overlay`, all from the no-axis column:

- A tab moves through the tab order with any arrow pair, and leaves the
  overlay at either end of the order.
- A climb passes over an overlay ancestor.
- A window that left becomes a tab again by moving back towards the
  overlay: it enters.
- Resizing a tab resizes the overlay in its parent. `ignore-move-edge`
  is removed; `overlay` has no handler of its own.

### `master-stack`

`master-stack` has two axes, so it drops its `:axis :horizontal`
declaration and names all four handlers (DEC-022). It stays flat: one
master, no new params.

Placement and the handlers read the roles from one function, in
`builtin-rules.lisp`, so they cannot disagree about who is the master:

```lisp
(master-and-stack children) → (values master stack)
;; the first child, and the rest
```

```
┌────────────┬───────────┐   m: master
│            │    s1     │   s1 … s3: stack, top to bottom
│     m      ├───────────┤
│            │    s2     │
│            ├───────────┤
│            │    s3     │
└────────────┴───────────┘
```

| question | child | `:left` | `:right` | `:top` | `:bottom` |
|---|---|---|---|---|---|
| step | master | `nil` | `(:swap s)`, `s` = `(entry-anchor stack …)` | `nil` | `nil` |
| step | stack `s` | `(:swap m)` | `nil` | `(:before` above`)`, `nil` at the top | `(:after` below`)`, `nil` at the bottom |
| beside | master | `(:before m)` | `(:after m)` | `nil` | `nil` |
| beside | stack `s` | `nil` | `nil` | `(:before s)` | `(:after s)` |
| move-edge | master | `nil` | move the divider | `nil` | `nil` |
| move-edge | stack `s` | move the divider | `nil` | trade with above, `nil` at the top | trade with below, `nil` at the bottom |

- entry: `:first` travelling `:right` (the newcomer becomes the master),
  `:last` otherwise.
- With one child there is no stack. Step is `nil` on every side;
  move-edge is `nil` on every side; beside answers as for the master.
- The master's step to the right is a swap, so the rest of the stack
  keeps its order. `entry-anchor` picks the partner, by the rule it
  uses for an entry across an axis (§ Default answers; `master-stack`'s
  own entry answer above does not use it): under `:after-recent` the
  most recently focused stack window,
  or the first stack window when none is in the history; under `:last`
  the last stack window.
- **A swap exchanges windows, not sizes.** Each window keeps its own
  weight (DEC-024). The old master brings its weight into the stack, and
  the new master's weight is ignored while it is the master. Stack
  heights can therefore change when the two weights differ. What stays
  fixed: `:ratio`, the order of the other stack windows, and every
  weight on its window. A swap that keeps each place's size is IMP-028.
- The move-edge rows are SL-003's, with `nil` where they returned the
  container unchanged for "no such edge".

### Geometry is the test oracle, not the contract

A handler's answer is not derived from placements (DEC-022). The tests
check it against them: when a step answer names `s` for `child` and
`side`, then under the rule's own placement in a nominal rect, the tile
of `s` lies on `side` of the tile of `child`. `overlay` is excluded: its
tiles coincide.

<!-- doctrine:section sec-2 -->
## Directional move

L1, `src/model/direction.lisp`. Decision: DEC-024.

```lisp
(tree-move tree window side &rest inputs &key &allow-other-keys) → tree
```

Moves `window` one step towards `side`. `inputs` go to the handlers
unread. The tree is returned unchanged when the window is absent or no
container has a place for it.

### Algorithm

`W` is the window, `P` its container, and `(W P G1 G2 … root)` its
lineage.

```mermaid
flowchart TD
  A[ask P: step for W towards side] -->|names a window sibling| B[move W within P<br/>W keeps its weight]
  A -->|names a container sibling S| C[ask S: entry towards side<br/>W leaves P and lands in S, weight 1]
  A -->|nil| D{next ancestor G,<br/>X = the child of G that holds W}
  D -->|ask G: beside X on side<br/>answers a position| E[W leaves P and lands in G<br/>at that position, weight 1]
  D -->|nil| D
  D -->|no ancestor left| F[tree unchanged]
  B --> N[normalise]
  C --> N
  E --> N
```

1. **Step.** Ask `P`'s `step` handler about `W`'s child.
   - The answer names a sibling whose item is a window: `(move-child
     children w answer)`. The weight travels with the window.
   - The answer names a sibling whose item is a container `S`, whatever
     the answer's form: **enter**. Ask `S`'s `entry` handler, remove `W`
     from `P`, and place a new child `(child W)` in `S` at the answer.
2. **Climb.** With no step, walk the lineage from `(P, G1)` upward. At
   each pair `(X, G)`, ask `G`'s `beside` handler about `X`'s child. At
   the first answer, remove `W` from `P` and place `(child W)` in `G`
   there. `P` itself is not asked: its `step` already said no.
3. **Nothing.** If no ancestor answers, the tree is unchanged. The root
   is not re-oriented (unlike i3).

Properties, each decided in DEC-024:

- **One step per press.** A climb lands beside the subtree it left, even
  when a container lies just beyond; a second press enters it.
- **Entry is one level.** The window lands in `S` itself, never in a
  container inside `S`.
- **Weights.** Within a container the weight travels. Into another
  container (enter or climb) the window arrives at weight 1 and its old
  weight is dropped. A container that collapses when the window leaves
  gives its weight to the survivor: that is `normalise`, unchanged.
- **Focus.** The edit does not touch focus. The moved window stays the
  invoking seat's focused window. Which tab an `overlay` shows has one
  rule, whichever seat moves: the primary seat's history, applied to
  the edited tree (§ Directional focus and the fresh plan). So when
  the primary seat moves a window, an `overlay` it enters shows it, and
  an `overlay` it left shows its next most recent tab (active child,
  ADR-004 §5). A move from a second seat leaves the primary seat's
  history as it was. The shown tab then changes only where that
  history picks a different window among an `overlay`'s new children:
  for example, an `overlay` whose shown tab was moved out shows its
  next most recent tab.

In the climb, the new child is placed in `G` before `X`'s child is
replaced by its rebuilt item, because the handler's answer names `X`'s
old child struct.

### Worked cases

Trees are written `rule: children`; a number after a colon inside
brackets is a weight. The named trees are the test catalogue's
(§ Verification).

| tree | move | case | result |
|---|---|---|---|
| `share-h: a b c` | `b` `:right` | step, window sibling | `share-h: a c b` |
| `share-h: a b c` | `c` `:right` | step `nil`, no ancestor | unchanged |
| `share-h: a b c` | `b` `:top` | across the axis, no ancestor | unchanged |
| `share-h: a (share-v: b c) d` | `a` `:right` | enter the column; across its axis, so by entry position: after its active child | `share-h: (share-v: b a c) d` when `b` was the more recent |
| `share-h: a [(share-v: b[:2] c[:3]) :5] d` | `b` `:right` | climb: beside the column in the row | `share-h: a c[:5] b d`: `b` arrives at 1, `c` takes the column's 5 |
| `share-h: a (share-h: b c) d` | `b` `:left` | step `nil` at the end; climb | `share-h: a b c d` |
| `share-h: a (overlay: b c) d` | `c` `:right` | end of the tab order; climb | `share-h: a (overlay: b) c d`: a one-tab overlay stays |
| `share-h: a (overlay: b) c d` | `c` `:left` | enter the overlay | `share-h: a (overlay: b c) d` |
| `share-h: a (overlay: b c) d` | `b` `:top` | first in the order; the row has no place above | unchanged |
| `share-h: a (share-v: b (share-h: c d))` | `c` `:top` | climb one level: beside the inner row in the column | `share-h: a (share-v: b c d)` |
| `master-stack: m s1 s2 s3` | `m` `:right`, `s2` most recent | swap | `master-stack: s2 s1 m s3` |
| `master-stack: m s1 s2 s3` | `m` `:right`, no stack window in the history | swap with the first stack window | `master-stack: s1 m s2 s3` |
| `master-stack: m s1 s2 s3` | `m` `:right`, entry position `:last` | swap with the last stack window | `master-stack: s3 s1 s2 m` |
| `master-stack: m s1[:5] s2` | `m` `:right`, `s1` most recent | swap; weights stay on their windows | `master-stack: s1[:5] m s2`: the stack was 5 to 1 and is now 1 to 1 |
| `master-stack: m s1 s2 s3` | `s3` `:top` | step | `master-stack: m s1 s3 s2` |
| `share-h: (share-v: l1 l2) m (share-v: r1 r2 r3)` | `m` `:left` | enter the left column | `share-h: (share-v: l1 m l2) (share-v: r1 r2 r3)` when `l1` was the more recent |

<!-- doctrine:section sec-3 -->
## Making containers: the hint and group

L1, `src/model/tree.lisp`. Decisions: DEC-025, DEC-026.

Directional move never makes a container. Two edits do: an insert
placed by a hint, around a window that is arriving; and `tree-group`,
around windows already in the tree. Both end in one internal function.

### The shared core

```lisp
(group-children children anchor members rule) → children
;; CHILDREN: one container's list.  ANCHOR: a child in it.
;; MEMBERS: the group's children, in order: each is a member of CHILDREN
;; (the anchor is one) or a new child.
```

The result is `children` with the anchor replaced by a child that holds
`(container rule :children members)`, and the other members that were in
`children` removed.

```lisp
(side-rule side) → share-h for :left and :right, share-v for :top and :bottom
(side-ordered side item anchor) → (item anchor) for :left and :top, else (anchor item)
```

### Weights of a group

Agreed by the user on 2026-12-04, in place of the unreviewed proposal
that DEC-026 carries.

A weight has meaning only among siblings (DEC-024). So:

1. **The group's weight** in the anchor's container is the sum of the
   weights of the members that were children of that container. The
   group takes exactly the space those members gave up.
2. **Inside the group**, members that were siblings of each other in
   the anchor's container keep their weights: they are still siblings,
   so the weights still mean the same. This needs two or more of them.
3. **Every other member has weight 1**: a member from another container
   (DEC-024: into another container, weight 1), a new window, and the
   anchor when no other member came from its container.

| group | weights before | group's weight | weights inside |
|---|---|---|---|
| siblings `a b` of `share-h: a[:2] b c` | 2, 1 | 3 | 2, 1 |
| the hint: target `t[:3]` and a new window | 3 | 3 | 1, 1 |
| `a[:2]` with `x` from another container | 2 | 2 | 1, 1 |
| siblings `a[:2] b` with `x` from elsewhere | 2, 1 | 3 | 2, 1, 1 |
| `a[:2]` alone (one member) | 2 | 2 | 1 |

- Every tile is guaranteed to stay where it was in one case only: the
  members are exactly a run of adjacent siblings, in their existing
  order, in a `share-h` container grouped under `share-h` (or
  `share-v` under `share-v`). With a different order, a member from
  elsewhere or another rule there is no guarantee: tiles move wherever
  the rules place them differently.
- **Difference from DEC-026's note.** The note says members that were
  the anchor's siblings keep their weights, with no exception. For an
  anchor that is the only such member, that puts a weight from the old
  container next to a weight of 1 from elsewhere. It also contradicts
  DEC-025, which is accepted: the hint's container holds the target and
  the new window at weight 1 each. Rule 3's last clause removes both
  problems, and makes the hint an instance of the group rule, not an
  exception to it.

### The insertion hint: `(:beside target side)`

`(tree-insert tree window (:beside target side))`, with `P` the
target's container (DEC-025):

1. Ask `P`'s `beside` handler about the target's child and `side`.
2. It answers a position: place the new child there. No container is
   made. `share-h: a b c` with `(:beside b :right)` gives `share-h: a b
   NEW c`. This is i3's behaviour for a split along the existing axis.
3. It answers `nil`: `(group-children children target (side-ordered side
   new target) (side-rule side))`. `share-h: a b c` with `(:beside b
   :bottom)` gives `share-h: a (share-v: b NEW) c`.

A target that is not in the tree places at `:last`. Which insert gets a
hint, and when a hint lapses, is cell state (§ Cell and adopt).

### `tree-group`

```lisp
(tree-group tree anchor members rule) → tree
```

`members` is an ordered list of windows that contains `anchor` once. The
anchor is replaced by a new container of `rule` whose children are
`members`, in that order. Every other member is removed from where it
was.

- **Signature.** DEC-026 wrote `(tree-group tree window others rule)`.
  That form cannot say where the anchor sits among the members, and the
  commands need it: `group-left` from `b` in `a b c` must give `(a b)`,
  not `(b a)`. So the list carries the order and includes the anchor.
- An absent anchor leaves the tree unchanged. Absent members are
  ignored. `members` without the anchor, or with a repeated window, is
  an error: a caller's mistake.
- Members from other containers are removed first, without normalising;
  then the anchor is found again and `group-children` applied; then
  `normalise` runs once. A container emptied by a removal is pruned, and
  a transparent container left with one child collapses, at the end.
- **Any rule works with two or more members.** `share-h`, `share-v` and
  `overlay` groups are made the same way.
- **One member** is the earlier scope's "wrap". Under an opaque rule it
  persists: `overlay` gives a one-tab overlay (REQ-025 criterion 3).
  Under a transparent rule `normalise` would undo it, so `tree-group`
  returns its input.
- **Every child of a transparent container below the root.** The
  container is left with one child, the group, and `normalise`
  collapses it: the group takes the container's place and weight.
  That is a real edit, and in effect a change to the container, in
  every case but one. The one: `members` is exactly the container's
  children, no more and in their order, and `rule` is the container's
  own. A container of those windows under that rule is already there,
  so `tree-group` returns its input, checked before any edit. The
  container keeps its params, on purpose: `tree-group` takes no params
  and does not reset them. With a member from elsewhere as well, a
  changed order or another rule, the edit goes ahead and the new group
  has the rule's default params. The root never collapses, so the same
  call on the root's children nests them.
- A later selection ("select windows, then give them a rule") calls the
  same edit.

| tree | call | result |
|---|---|---|
| `share-h: a b c` | anchor `b`, members `(a b)`, `share-v` | `share-h: [(share-v: a b) :2] c` |
| `share-h: a (share-v: b c) d` | anchor `a`, members `(a b)`, `share-h` | `share-h: (share-h: a b) c d` |
| `share-h: a b` | anchor `a`, members `(a b)`, `overlay` | `share-h: [(overlay: a b) :2]` |
| `share-h: a b` | anchor `a`, members `(a)`, `overlay` | `share-h: (overlay: a) b` |
| `share-h: a b` | anchor `a`, members `(a)`, `share-v` | unchanged, `eq` |
| `share-h: a (share-v: b c) d` | anchor `c`, members `(b c)`, `share-v` | unchanged, `eq` |
| `share-h: a (share-v: b c) d` | anchor `c`, members `(b c)`, `overlay` | `share-h: a (overlay: b c) d` |
| `share-h: a (share-v: b c) d` | anchor `c`, members `(b c d)`, `share-v` | `share-h: a (share-v: b c d)` |
| `share-h: a (master-stack :ratio 2/3: b c)` | anchor `b`, members `(b c)`, `master-stack` | unchanged, `eq`; the ratio stays 2/3 |
| `share-h: a b` | anchor `a`, members `(a b)`, `share-h` | `share-h: [(share-h: a b) :2]` |

In the second row `b` leaves the column, which collapses to `c` with the
column's weight; `a` and `b` are at weight 1 inside the group, and the
group has `a`'s weight.

<!-- doctrine:section sec-4 -->
## Resize: the climb

L1, `src/model/resize.lisp`. Decision: DEC-028. SL-003 decided that an
edge the container does not have passes to the nearest ancestor that
has it; this slice implements that.

```lisp
(tree-move-edge tree window edge delta) → tree
```

Walk the lineage `(W P G1 … root)` from the pair `(W, P)` upward. At
each pair `(X, G)`, call `G`'s `move-edge` handler with `X`'s child:

```lisp
(funcall (rule-handler (container-rule g) :move-edge) g child edge delta)
```

- **It returns a container:** the edge belongs to `G`. `replant` that
  container, `normalise`, stop. A container `eq` to `G` means the edge
  exists and cannot move (a side is at the floor); the tree is then
  returned unchanged. The climb does not go on to an outer edge.
- **It returns `nil`:** `G` has no such edge for that child. Go up.
- **No ancestor is left:** the tree is unchanged.

The same convention as the direction handlers: `nil` is "not in this
container" (§ Rules and direction lists each rule's `nil` cases).

- `delta` is a fraction of the extent of the container whose edge moves,
  and the floor (`*minimum-share*`) is measured against the same extent.
  The same `delta` is offered at each level. One press therefore moves
  an outer edge by more pixels than an inner one.
- At an ancestor, the child that grows is the whole subtree holding the
  window. Its own children keep their weights, so they keep their
  proportions.
- `trade-edge` returns `nil` when the edge has no sibling. Today it
  returns the children unchanged, which is the ambiguity DEC-028 removes.
  Its two callers, `default-move-edge` and `move-stack-edge`, answer
  `nil` when it does. Neither passes that `nil` on as a list of
  children: `replace-children` would read it as "no children".
- A resize under `overlay` now resizes the overlay in its parent.

| tree | call | result |
|---|---|---|
| `share-h: a (share-h: b c) d` | grow `c` `:right` | the inner row has no edge right of `c`; the root trades between the inner row and `d` |
| `share-h: a (share-h: b c) d`, `c` at the floor of the inner row | grow `b` `:right` | the inner edge is `b`'s and cannot move: unchanged. The root's edge is not tried. |
| `share-h: a (share-v: b c) d` | grow `b` `:right` | across the column's axis; the root trades between the column and `d` |
| `share-h: a (overlay: b c) d` | grow `c` `:left` | the overlay answers `nil`; the root trades between the overlay and `a` |
| `share-h: a b c` | grow `b` `:top` | no ancestor has the edge: unchanged |

<!-- doctrine:section sec-5 -->
## Directional focus and the fresh plan

Decisions: DEC-018, DEC-027, DEC-032.

### `plan-neighbour`

L1, `src/model/direction.lisp`.

```lisp
(plan-neighbour plan window side) → window or nil
```

The visible window nearest `window` on `side`: gliver's algorithm
(`docs/GLIVER-VS-ARGEN.md` §5.10).

1. `me` is `window`'s rect in the plan, read even when the window is
   hidden. With no plan entry the answer is `nil`.
2. **Candidates** are the other plan entries that are visible. This one
   test excludes hidden `overlay` tabs and zero-area windows, because
   the evaluator marks a zero-area leaf hidden.
3. A candidate is **beyond** when its centre is strictly past my centre
   towards `side`.
4. A candidate is **strict** when it is beyond and its near edge is at
   or past my far edge.
5. The pool is the strict candidates, or all the beyond candidates when
   none is strict (the diagonal fallback).
6. The answer is the pool member whose centre is nearest mine, by
   squared distance. A tie goes to the earlier plan entry. An empty pool
   gives `nil`: there is no wrap at the edge of the screen.

One projection states the four sides once:

```lisp
(side-span rect side) → (values near far)
;; The rect's extent along SIDE's axis, signed so that "towards SIDE" is
;; always greater:
;;   :right  (x, x + width)       :left  (−(x + width), −x)
;;   :bottom (y, y + height)      :top   (−(y + height), −y)
;; beyond:  near(c) + far(c) > near(me) + far(me)
;; strict:  near(c) ≥ far(me)
```

Plan rects are integers and half-open. Centres are compared doubled
(`near + far`), so every comparison stays in integers.

```
┌──────┐ ┌──────┐
│  a   │ │  b   │       from a, :right
└──────┘ └──────┘         strict: b, d          (c overlaps a's columns)
┌────────────┐ ┌───┐      nearest centre: b
│     c      │ │ d │    from c, :top
└────────────┘ └───┘      strict: a, b          nearest centre: a
```

The same function picks the partner for the group commands, and its
geometric test is the oracle for the direction handlers (§ Rules and
direction).

RSK-001 (a zero-area window can hold focus unseen) stays deferred.
Directional focus cannot select such a window; it can still start from
one.

### The fresh plan

Commands run one after another when `manage` drains the mailbox, before
`arrange` replans. A command that read the stored plan would see the
tree and the focus as they were before the earlier commands of the same
drain. So a command that needs geometry evaluates a plan when it runs
(DEC-032).

```mermaid
sequenceDiagram
  participant K as key presses
  participant M as manage
  participant C as cell
  K->>M: move-right, then focus-right (queued)
  M->>C: move-right: edit-tree
  M->>C: focus-right: fresh-plan (evaluates the edited tree; stores nothing)
  Note over M,C: reap, adopt
  M->>C: arrange: replan (evaluates and stores)
  Note over C: render reads only the stored plan
```

```lisp
;; src/wm/cell.lisp
(evaluate-cell cell area history) → plan   ; '() without an area or on failure; stores nothing
(replan cell area history) → plan          ; empties the stored plan, then stores (evaluate-cell …)

;; src/wm/wm.lisp
(plan-inputs wm) → (values area history)   ; (wm-area wm), the primary seat's focus history
(fresh-plan &optional (wm *wm*)) → plan    ; (evaluate-cell cell area history)
(arrange wm)                               ; (replan cell area history), then send
```

- `plan-inputs` is the only place that chooses the area and the history
  for an evaluation. `arrange` and `fresh-plan` both call it, so a fresh
  plan and the next stored plan cannot differ in their inputs.
- **Two seats.** The plan follows the primary seat's history, as in
  SL-003: it decides which `overlay` tab is visible. The window a
  command starts from is the invoking seat's focus. Directional move
  uses the invoking seat's history for recency (§ Rules and direction).
- **Fresh** means: the command sees the edits and focus changes of
  earlier commands in the same drain. Windows that closed or opened
  since the last manage sequence are still as the tree has them, until
  reap and adopt run.
- A failed evaluation warns, as in `arrange`, and gives the empty plan.
  With an empty plan `plan-neighbour` answers `nil` and the command does
  nothing.
- The stored plan keeps its two writers (`replan`,
  `cell-remove-windows`). `render` is its only production reader;
  `cell-plan` also serves the REPL and tests.
- Cost: one extra evaluation for each focus or group command.

<!-- doctrine:section sec-6 -->
## Cell and adopt

L2, `src/wm/cell.lisp` and `src/wm/wm.lisp`. Decision: DEC-025. The
plan functions are in § Directional focus and the fresh plan.

### The hint slot

```lisp
(defstruct cell tree plan hint)      ; hint: (target side), or nil

(cell-hint cell) → hint              ; reader, for the REPL and tests
(set-hint cell target side)          ; writer 1: the split command
(take-hint cell) → hint              ; writer 2: adopt; returns the hint and clears it
(cell-remove-windows cell windows)   ; writer 3: also clears a hint whose target is among WINDOWS
```

The three writers are in `cell.lisp`, like the writers of the tree and
the plan. A new hint replaces the old one. There is no cancel command.

### Lifetime

```mermaid
stateDiagram-v2
  [*] --> none
  none --> pending: split (set-hint)
  pending --> pending: split (replaces it)
  pending --> none: a window is adopted (take-hint), used or not
  pending --> none: its target leaves the cell
```

The hint is **one shot**: the next adopted window takes it, whatever
happens next. It is **used** only if its target is the focused window at
that moment. No code runs on a focus change; the check is made once, at
the insert. So:

- Split on `a`, focus `b`, a window opens: placed by
  `*new-window-position*`. The hint is gone.
- Split on `a`, focus `b`, focus `a` again, a window opens: placed by
  the hint.

Nothing draws the hint yet, so it must not act where the user is not
looking, nor outlive one insert. DEC-025 defers a longer life until
hints can be drawn.

### Adopt

The decision is the pure function, extended (L1, `tree.lisp`):

```lisp
(policy-position policy focused &optional hint) → a tree position
```

| hint | position |
|---|---|
| `(target side)` with `target` the focused window | `(:beside target side)` |
| none, or its target is not focused | by `policy`, as in SL-003 |

`adopt-window` reads the primary seat's focus, takes the hint, and
inserts at `(policy-position *new-window-position* focused hint)`. It
then gives the seat the focus on the new window, as now.

- When several windows are adopted in one manage sequence, the first
  takes the hint. The second is placed by policy, after the first.
- **Two seats.** The split command sets the hint on the invoking seat's
  focused window. Adopt compares it with the primary seat's focus,
  because adopt already places by the primary seat. A hint set from a
  second seat is used only if the primary seat focuses the same window.
  This follows SL-003's choice and moves with it (IMP-003, IMP-004).

### Reap

`cell-remove-windows` empties the plan, removes the windows from the
tree and clears a hint whose target is one of them, in that one call.
Reap therefore never leaves a hint naming a window it removed. A REPL
edit that removes the target leaves the hint. That does no harm: the
next adopted window clears it, and an insert beside a target that is not
in the tree places at `:last` (§ The insertion hint).

### Authority

SL-003's table gains one row:

| question | answered by |
|---|---|
| Where does the next new window go? | the cell's hint, then `*new-window-position*` |

<!-- doctrine:section sec-7 -->
## Commands and bindings

L5, `src/commands/commands.lisp`. Decisions: DEC-026, DEC-029, DEC-030.

A command acts on the invoking seat's focused window in the current
cell. With no focused window it does nothing, except the rule commands.

### Functions with arguments

Ordinary exported functions, for the REPL and for a binding through a
lambda. Each directional family has one:

| function | does |
|---|---|
| `(focus side)` | focus `(plan-neighbour (fresh-plan) focused side)`, if any |
| `(move side)` | `tree-move` towards `side`, with the inputs `:history` (the invoking seat's focus history) and `:entry-position *entry-position*` |
| `(split side)` | `(set-hint cell focused side)` |
| `(group side &optional (rule (side-rule side)))` | find the partner `(plan-neighbour (fresh-plan) focused side)`; if there is one, `(tree-group tree focused (side-ordered side partner focused) rule)` |
| `(move-edge edge delta)` | unchanged |
| `(set-rule rule &optional (target …))` | `tree-set-rule` on `target` |
| `(cycle-rule &optional (target …))` | `set-rule` with the rule after the target container's in `*rules*` |

- **The default target** of `set-rule` and `cycle-rule` is the focused
  window, or `:root` when nothing is focused, so a layout can be chosen
  in an empty cell (DEC-020). With a focused window that is not in the
  tree they do nothing; they do not fall back to the root.
- **`cycle-root-rule`** is `(cycle-rule :root)` (DEC-029). In a nested
  tree the root's rule may have no window child to focus; this reaches
  it. A target reaches the root or a container that has a window child.
  A container between them whose children are all containers has no
  target: no key and no `set-rule` call reaches it. That takes three
  levels of nesting. At the REPL only a hand-written `edit-tree`
  function changes it. IDE-004 (container selection) is the general
  answer.
- **`group`'s default rule is chosen by side:** `share-h` for `:left`
  and `:right`, `share-v` for `:top` and `:bottom`, with the partner
  first when it is on the `:left` or `:top`. `side-rule` names a rule,
  not an axis. With the default axis traits the two windows stay on the
  sides they were: side by side, or one above the other. With the
  traits changed at the REPL (§ Rules and direction) they may not. No
  tile moves in the case § Making containers guarantees: the partner is
  the adjacent sibling and the container's rule is the group's rule.
  Otherwise the group takes the focused window's place in the tree,
  the partner leaves its own, and tiles can move.
  `cycle-rule` then changes the group's rule, for example to `overlay`
  for tabs.
- **`*entry-position*`** (L5, documented), default `:after-recent`; the
  other value is `:last`. It sits beside `*resize-step*`.

### Commands

A key binding cannot carry an argument yet (IMP-019), so each family has
four commands of no arguments. One macro defines a family:

```lisp
(define-side-commands focus (side) (focus side))
(define-side-commands grow (side) (move-edge side *resize-step*))
;; defines focus-left, focus-right, focus-up, focus-down
;; with SIDE bound to :left, :right, :top, :bottom
```

`define-resize-command` is replaced by two uses of it.

| family | commands |
|---|---|
| focus | `focus-left`, `focus-right`, `focus-up`, `focus-down` |
| move | `move-left`, `move-right`, `move-up`, `move-down` |
| split | `split-left`, `split-right`, `split-up`, `split-down` |
| group | `group-left`, `group-right`, `group-up`, `group-down` |
| grow, shrink | unchanged names |

`focus-next`, `focus-previous`, `focus-last`, `swap-next`,
`swap-previous`, `promote`, `spawn-terminal` and `close-window` do not
change. `focus-next` and `focus-previous` are how a hidden tab is
reached.

### Default root keymap

| keys | command |
|---|---|
| `Super` + arrow | `focus-<direction>` |
| `Super+Shift` + arrow | `move-<direction>` |
| `Super+Alt` + arrow | `split-<direction>` |
| `Super+Alt+Shift` + arrow | `group-<direction>` |
| `Super+Ctrl` + arrow | `grow-<edge>` (unchanged) |
| `Super+Ctrl+Shift` + arrow | `shrink-<edge>` (unchanged) |
| `Super+Next`, `Super+Prior` | `focus-next`, `focus-previous` |
| `Super+Shift+Next`, `Super+Shift+Prior` | `swap-next`, `swap-previous` |
| `Super+w` | `cycle-rule` (unchanged) |
| `Super+Shift+w` | `cycle-root-rule` |
| `Super+Return`, `Super+Tab`, `Super+Shift+q`, `Super+Shift+Return` | `spawn-terminal`, `focus-last`, `close-window`, `promote` (unchanged) |

That is 34 bindings: six arrow families (24), two page-key pairs (4),
two rule keys and four others. DEC-030's text says 35; its table, which
this one copies, gives 34. The table is taken as the decision and the
count is corrected at reconciliation.

`Super+Left` and `Super+Right` no longer mean `focus-previous` and
`focus-next`; `Super+Shift+Left` and `Super+Shift+Right` no longer mean
`swap-previous` and `swap-next`.

### Threading

Unchanged: a command runs on the WM thread, from a key press or through
`call-in-wm`. `fresh-plan` reads WM state, so it has the same guard as
`current-cell`.

<!-- doctrine:section sec-8 -->
## Verification

Decisions: DEC-031, DEC-032. The pure model carries the coverage;
headless tests are kept to what nothing else can show.

**Division of labour.** Named cases state what was decided. Properties
state what must never break. Exact handler answers and focus winners
live in named rows, because a property such as "the answer lies on that
side" also passes for a handler that always answers `nil`.

### Named trees

One catalogue, in the new `t/named-trees.lisp`, used by every test file.
The tables in this design use the same names.

| name | tree |
|---|---|
| `flat-row` | `share-h: a b c` |
| `column-in-row` | `share-h: a (share-v: b c) d` |
| `row-in-row` | `share-h: a (share-h: b c) d` |
| `tabs-in-row` | `share-h: a (overlay: b c) d` |
| `three-deep` | `share-h: a (share-v: b (share-h: c d))` |
| `master-stack` | `master-stack: m s1 s2 s3` |
| `centred` | `share-h: (share-v: l1 l2) m (share-v: r1 r2 r3)` |

The fixtures must be able to tell right from nearly right:

- `column-in-row` has unequal weights on the column and on its
  children. A climb out of it then shows both that the mover arrives at
  weight 1 and that the survivor takes the column's weight.
- Recency cases make the recent child one other than the first.
- Resize has a case where an inner and an outer edge both qualify and
  the inner one is at its floor (the climb must stop), and a case where
  the inner handler answers `nil` (the climb must reach the outer edge).
- `cycle-root-rule` is tested on a root whose children are all
  containers.

### Decision tables

One row per decided behaviour, read as "in this tree, this operation on
this window gives this tree". Each table in this design is a test table.

| file | covers |
|---|---|
| `t/tree.lisp` | `lineage` (present, nested, absent) and `replant` (weights kept, sharing, `eq` when unchanged); the target table of DEC-020, including the type error on `nil`; `place-child` and `move-child` per position; `tree-insert` with `(:before w)` and `(:beside target side)` in both outcomes; an absent reference places at `:last`; the group weight table; the `tree-group` table; `policy-position` with a hint; `tree-swap` and `tree-promote` on a nested window |
| `t/rules.lisp` | `rule-axis`; `rule-handler` defaults and overrides; `share-h` follows a changed axis trait, and signals with none; the resize climb table; the two edge-move handlers (`default-move-edge`, `master-stack-move-edge`) answer `nil` where § Rules says so, and keep every child when they do |
| `t/direction.lisp` (new) | `axis-step`; the default answers table, per question and side; the `master-stack` table; `entry-anchor` for both entry positions, with and without history; the worked cases of `tree-move`; `side-span`; `plan-neighbour`: a farther strict candidate beats a nearer diagonal one, the diagonal fallback, no wrap, hidden entries are not candidates, a hidden current window still has neighbours, no entry gives `nil`, a tie goes to plan order |
| `t/cell.lisp` | the hint as cell state (below); `evaluate-cell` stores nothing; `replan` stores |
| `t/commands.lisp` | each family against a hand-built WM; `cycle-rule` and `cycle-root-rule` targets; `cycle-rule` with a focused window that is not in the tree changes nothing; the two freshness tests (below); the default keymap binds exactly the table of § Commands |

**The hint as cell state.** These run the real split, adopt and remove
paths in the compositor-free WM fixture, with explicit focus changes:

- hint on `a`, focus `b`, insert `x`, focus `a`, insert `y`: both
  inserts are placed by policy. The hint did not persist.
- hint on `a`, focus `b`, focus `a`, insert `x`: placed by the hint. A
  focus change did not clear it.
- a second split replaces the hint; removing the target clears it.
- two seats, in `share-h: a b`: a second seat focused on `b` runs
  `split-down` while the primary seat focuses `a`; insert `x`. It is
  placed by policy, so `b` is still a child of the root, and the hint
  is gone. Honouring the hint would give `a (share-v: b x)`. The same
  with the primary seat also on `b` gives `a (share-v: b x)`.

**Freshness** (DEC-032), at command level without a compositor. In
each, the stored plan is the same object afterwards.

- Tree: publish `flat-row` with focus on `a`. Run `move-right`, then
  `focus-right`, without arranging. The row is `b a c`, so focus lands
  on `c`; the stored plan would give `b`. With `group-right` in place of
  `focus-right`, `a` is grouped with `c`.
- Visibility: publish `tabs-in-row` with `b` visible and focused. Run
  `focus-next` twice (to `c`, then `d`), then `focus-left`, without
  arranging. It picks `c`; the stored plan still shows `b`.

- Two seats: in `tabs-in-row`, the primary seat's history is `(a b)`
  and the invoking seat's is `(d c)`. `focus-left` from the invoking
  seat selects `b`. Starting from the primary seat's focus finds no
  target; evaluating with the invoking seat's history selects `c`.

**Focus after a move** (the answer to the slice's "focus after a move"
question). A named case with an overlay at both ends, moved by the
primary seat: a window moves from one overlay to another. The source
shows its next most recent tab and the destination shows the moved
window.

### Properties

In `t/properties.lisp`, over generated nested trees and edit sequences,
with SL-003's fixed random state.

- **Windows are conserved.** From a canonical start, after each edit,
  the leaf ids from an independent walk of the tree and the ids in the
  plan (hidden entries included) both equal the expected multiset. The
  expectation is seeded from the input literal, so a traversal that
  skips a subtree cannot confirm its own omission. A hinted insert is
  two edits in the sequence, set-hint then insert.
- **Canonical form** holds after each edit, by an independent predicate
  written from the definition, not by `normalise` being a fixed point
  (today's only check).
- **An edit that changes nothing returns its input**, extended to the
  new edits.
- **Handlers agree with geometry** (DEC-022): for each rule with
  placements that differ, and each step answer naming `s`, the tile of
  `s` under the rule's own unrounded placement lies on that side of the
  child's tile, by an independent comparison.
- **Directional focus** returns a visible window whose centre is beyond
  the current one's, or nothing.
- **A hint whose target is not focused** does not change where the
  window lands.
- **The focused window stays visible.** After each edit, when
  evaluation succeeds and the primary seat's focused window is still in
  the tree, its plan entry exists, and is visible if its rounded rect
  has area. This is claimed for the built-in rules and the primary seat
  only: the plan follows the primary seat's history, and a custom rule
  may hide its active child.
- Edge moves keep SL-003's two properties (the traded sum; the floor),
  now on nested trees through the climb.

Generation is biased towards valid moves, groups across containers, and
hint-then-adopt pairs, so the new paths are exercised and not mostly
refused.

### Headless river tests

Three, each with a failure that can be observed.

1. **Split.** Set a hint across the container's axis, open a window,
   and wait passively for the sizes the fixture predicts, keyed to the
   clients. Only river can show the proposal was sent and taken.
2. **Move out.** A window leaves a column; a settled client size
   changes to the size of the flat layout. The exact collapse is
   asserted in the pure table, because a transparent one-child container
   gives the same sizes as its collapsed form.
3. **A real binding.** In `column-in-row`, focus `b` and press
   `Super+Right`. A marker typed next must reach `d`. The old tree-order
   binding would send it to `c`.

### Human check

In a nested river session: build `tabs-in-row` by hand with group and
`cycle-rule`; move a tab out and back; split in each direction; resize
a tab and see the overlay's edge move. Recorded in the slice notes.

### Gates

`just test`, `just lint` (zero warnings, POL-001, with the layer check)
and `just integration`.

<!-- doctrine:section sec-9 -->
## Code impact

| Path | Change |
|---|---|
| `src/model/rule.lisp` | `rule-traits` gains `step`, `beside`, `entry`; add `rule-axis`, `rule-handler`, `axis-step` |
| `src/model/tree.lisp` | add `lineage`, `replant`, the target resolver, `place-child`, `move-child`, `group-children`, `side-rule`, `side-ordered`, `tree-group`; `tree-insert` gains `(:before w)` and `(:beside target side)`; `policy-position` takes a hint; `tree-container-of` loses its root fallback; `tree-set-rule` and `tree-set-param` take a target; `update-container-of` and `update-child` removed |
| `src/model/builtin-rules.lisp` | `share-h` and `share-v` read `rule-axis`; add `master-and-stack`; `master-stack` drops its axis and names its direction handlers; `overlay` names no handler |
| `src/model/resize.lisp` | `tree-move-edge` climbs; `trade-edge` and the handlers that call it answer `nil` for "not my edge"; `edge-direction` moves to `rule.lisp` as `axis-step`; `move-edge-handler` and `ignore-move-edge` removed |
| `src/model/direction.lisp` | new: `default-step`, `default-beside`, `default-entry`, `entry-anchor`, the three `master-stack` direction handlers, `tree-move`, `side-span`, `plan-neighbour` |
| `src/model/plan.lisp` | no change in behaviour; `most-recent-child` gains a second caller |
| `src/wm/cell.lisp` | `hint` slot, `cell-hint`, `set-hint`, `take-hint`; `cell-remove-windows` clears a hint; `evaluate-cell`; `replan` stores its result |
| `src/wm/wm.lisp` | `plan-inputs`, `fresh-plan`; `arrange` uses `plan-inputs`; `adopt-window` takes the hint |
| `src/commands/commands.lisp` | `focus`, `move`, `split`, `group`, `*entry-position*`, `define-side-commands` and the four new families; `cycle-root-rule`; `set-rule` and `cycle-rule` take a target; the default keymap |
| `src/packages.lisp` | exports follow: the new commands and functions; `seat-focus-history` leaves the test hooks for the real exports; the rule-author surface gains the trait readers, `rule-axis`, `axis-step`, `entry-anchor` |
| `orrery.asd` | model gains `direction` after `plan`; tests gain `named-trees` and `direction` |
| `t/named-trees.lisp`, `t/direction.lisp` | new |
| `t/tree.lisp`, `t/rules.lisp`, `t/plan.lisp`, `t/cell.lisp`, `t/commands.lisp`, `t/properties.lisp` | the tables and properties of § Verification; about a dozen calls that pass `nil` change to `:root`; `ignore-move-edge` tests go |
| `t/arrangement.lisp`, `t/bindings.lisp`, `t/headless.lisp` | the three headless tests and their helpers |
| `t/layers.lisp` | the facade export list |
| `README.md`, `.doctrine/project-orientation.md` | default keys, the new commands, the file map; the one-time restart below |

Unchanged: `src/model/geometry.lisp`, `src/model/lists.lisp`,
`src/wm/seat.lisp`, `src/wm/bindings.lisp`, `src/river/`, `src/session/`.
The slice scope listed `src/wm/seat.lisp` and
`src/session/keymaps.lisp`; neither needs a change: adopt is in
`wm.lisp`, and the default keymap is in `commands.lisp`.

Load order in `orrery.model`: `lists`, `geometry`, `rule`, `tree`,
`builtin-rules`, `resize`, `plan`, `direction`. `tree.lisp` and
`resize.lisp` reach handlers only through `rule-handler`, which returns
a name, so neither needs `direction.lisp` loaded first. `axis-step` is
in `rule.lisp` because `resize.lisp` and `direction.lisp` both use it.

**Upgrading a running session.** This slice adds slots to two structs,
`rule-traits` and `cell`. SBCL refuses to redefine a struct with a
different layout while instances exist, and a running session holds
both: traits on the rule symbols, the cell in the WM. So the README's
"reload orrery to pick up changes" does not carry a session across this
slice. Start a fresh Lisp image once after it lands. The README's
reload section and the facade's docstring in `packages.lisp` say so, as
the docstring already does for SL-002's package split. A live migration
is not built: it would be exercised once.

**Order of work** (for planning, from the slice scope): IMP-021 first,
that is, targets and the lineage with the existing behaviour kept. The
rest builds on it.

### Governance

Binding and followed: ADR-002 (commands and edits run on the WM thread,
in a manage sequence), ADR-003 (every decision here is an L1 function;
L2 gains state and a plan function, no decisions), ADR-004, ADR-005
(the hint and the plan are per cell), POL-001, CON-001 and DEC-017
(every operation has a key), DEC-018, DEC-020 to DEC-032.

Text this design makes stale, revised at reconciliation as in SL-003:

| record | revision |
|---|---|
| ADR-004 §2 | a rule answers direction through handlers; `master-stack` has no axis; an edge-move handler returns `nil` for "not my edge"; `overlay` passes edge moves up |
| ADR-004 §4 and Consequences | the next insert takes the hint either way, and uses it only if its target is focused at that insert |
| ADR-004 §6 and its diagram | directional focus reads a plan evaluated on demand |
| DEC-018 | handlers in place of the axis; entering and climbing; the order fallback applies when a rule declares neither an axis nor a direction handler |
| REQ-014 criterion 3, REQ-025 criteria 1 and 2 | wording: handler, entering, climbing; a hint makes a container only when the target's container has no place on that side |
| DEC-011 | the default root keymap (34 bindings) |
| DEC-026 | `tree-group`'s signature and the weight rule, as § Making containers has them |
| DEC-024 | the master's swap partner: "or the last" is the `:last` entry position; under `:after-recent` with no stack window in the history it is the first stack window (user, 2026-12-04) |
| DEC-029 | the REPL reaches the root by `:root`, and any other container only through a window child; a container below the root with only container children needs a hand-written edit |
| DEC-030 | the count: 34, not 35 |
| SL-003 design, § Cell | "a command may read the last plan" no longer holds for focus and group |
| backlog | IMP-009 and IMP-021 resolved; IMP-026 loses its axis part; RSK-001 updated |

### Open items

- **Agent's choices not fixed by a decision,** each cheap to change:
  three handler slots, not one; `axis-step` in `rule.lisp`; the names
  `replant`, `plan-neighbour`, `fresh-plan`, `entry-anchor`, and the
  short function names `focus`, `move`, `split`, `group`; the hint is
  used by the primary seat's focus.
- **Carried risks:** RSK-001 (zero-area focus), deferred again with a
  wider reach under nesting. Whether auto-normalisation's different
  lifecycle for `share` and `overlay` containers is pleasing is open by
  use (DEC-026); transparency is one trait and can be tried at the REPL.
- **Waiting on drawing** (the likely next slice): the hint's lifetime,
  IDE-002 (swap cursor), IDE-004 (container selection), tab bars.
- **Follow-ups not in scope:** IMP-028 (swap across containers),
  IDE-003 (panes with a capacity), IMP-019 (bindings with arguments,
  which would replace the per-direction commands).

