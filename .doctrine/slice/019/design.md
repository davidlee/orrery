<!-- doctrine:section sec-overview -->
## Overview

### What changes

`master-stack` today places its first child, the master, on the left at
`:ratio` of the width and stacks the rest on the right. This design gives it
three columns: a left stack, the master, a right stack. One new param,
`:left-max`, says how many stack windows may sit left of the master. That one
number gives all three master positions that REQ-009 (the master-stack layout
requirement) asks for:

```
 :left-max 0 (default)     :left-max 1              :left-max :all
 master left               centred                  master right
 ┌─────┬────┐              ┌───┬─────┬───┐          ┌────┬─────┐
 │     │ s1 │              │   │     │ s2│          │ s1 │     │
 │  m  ├────┤              │s1 │  m  ├───┤          ├────┤  m  │
 │     │ s2 │              │   │     │ s3│          │ s2 │     │
 └─────┴────┘              └───┴─────┴───┘          └────┴─────┘
```

Around that column model the design changes six things:

1. **Placement and resize** read the columns. When centred, the two side
   columns stay equal in width.
2. **The four direction handlers** (step, beside, entry, move-edge) are
   written once over the columns. A window at the top or bottom of a side
   column can hop to the same end of the other column.
3. **Mirror** becomes something a rule may define. master-stack's mirror swaps
   its columns and keeps the master.
4. **A command, `adjust-left-max`**, moves the master one step left or right
   among the columns.
5. **A new-window policy, `:first-in-focused`**, makes a new window the first
   child of the container holding the focus: the master, in a master-stack.
   This is REQ-009's third criterion.
6. **Rule-owned params.** A container keeps one params entry per rule, so a
   rule never reads a key another rule wrote (IMP-023, the shared-key hazard,
   folded into this slice because `:left-max` would widen it).

The diagrams in this design that show screen geometry are plain text, because
a box drawing shows a layout directly and Mermaid cannot.

### Terms

| term | meaning |
|---|---|
| master | the first child of a master-stack container |
| stack | the other children, in order; `n` is their number |
| `:left-max`, `k` | the param: a non-negative integer or `:all` |
| left count | how many stack children sit left of the master: `n` for `:all`, else `min(k, n − 1)`, never below 0 |
| left column, right column | the first *left count* stack children, and the rest |
| centred | both side columns hold a window |
| side layout | exactly one side column holds a window |
| lone master | no stack; the master fills the area |
| hop | a move from one end of a side column to the same end of the other |
| params entry | the plist of params one rule owns on one container |

The left count uses `n − 1` for an integer `k` so that the right column fills
first: with one stack window the master stays on the left, and the master
does not change sides as the second stack window comes and goes. Only `:all`
puts every stack window on the left.

### Where the work sits

Every decision here is a pure function in the model layer (ADR-003: pure
decisions below, thin appliers above). No protocol code changes.
`src/packages.lisp` exports the new names.

| file | what it gains |
|---|---|
| `src/model/rule.lisp` | the `mirror` trait |
| `src/model/builtin-rules.lisp` | `left-count`, `master-columns`, the three-column placement; `left-max-adjusted` |
| `src/model/resize.lisp` | edge moves over columns |
| `src/model/direction.lisp` | step, beside and entry over columns; the hop; `tree-move`'s `(:replace …)` branch |
| `src/model/tree.lisp` | the params entry accessors and writer, the mirror dispatch, `:first-in-focused` |
| `src/model/plan.lisp` | rules and reserve functions receive their own entry |
| `src/model/restart-state.lisp` | the saved format number goes up; the encoder filters inside an entry |
| `src/commands/commands.lisp` | `adjust-left-max`; `mirror` through the trait; two `shape-mode` bindings |

### Compatibility

Two boundaries come with this change; both follow existing practice.

- **A fresh Lisp image.** The `rule-traits` struct gains a slot, and SBCL
  cannot redefine a struct's layout in a running image. The REPL API
  docstring in `src/packages.lisp` gains the usual line: start a fresh image
  once after SL-019 lands.
- **Saved state.** The stored shape of params changes, so the restart-state
  format number goes up and an older file is discarded with a report, as
  SL-017's design rules for every change of shape. § Rule-owned params gives
  the detail.

### Decisions this design rests on

| record | ruling |
|---|---|
| DEC-205 | a step handler may answer `(:replace CHILDREN ENTRY)`: the parent's children reordered and the rule's new params entry |
| DEC-206 | a container holds one params entry per rule; a rule sees only its own |
| DEC-207 | the entry is keyed by the rule's name as a keyword |
| DEC-208 | `adjust-left-max` acts on the nearest master-stack at or above the selection's container |
| DEC-209 | a rule may own its mirror; master-stack's swaps its columns |
| ADR-004 | layout state is a stored tree with rules; geometry is derived |

One rule settled in this design run has no record of its own. A window
entering from one side, or placed beside the master on one side, joins that
side's column if the column will exist once the window is in; otherwise it
becomes the master. § Handlers states it in full, with the place in the
column the window takes.

### Boundaries

Not in this design: panes and master layouts as composed trees (IDE-003); a
centred lone window (the scrolling layout, REQ-013); a per-container
"newcomer becomes master" param; declared param schemas (IMP-055); a
`set-param` command (IMP-019); the `clamp-transfer` minimum fix (IMP-026
F-22).

<!-- doctrine:section sec-params -->
## Rule-owned params

### Current and target

Today a container's params are one flat plist. `tree-set-rule` keeps it across
a rule switch on purpose, so master-stack's `:ratio` survives a trip through
`overlay`. The cost is that every rule reads the same keys: a `:ratio` written
for one rule is read by any other rule that uses that name.

Target (DEC-206): the container's params are a plist of entries, one per rule,
and a rule reads and writes only its own.

```lisp
;; container-params of one container that has been master-stack and tabbed
(:master-stack (:ratio 1/3 :left-max 2)
 :tabbed       (:bar-height 20))
```

The key is the rule symbol's name interned as a keyword (DEC-207):
`orrery.model:master-stack` gives `:master-stack`.

### Interface

Three functions in `src/model/tree.lisp`, beside the `params` type, with a
helper `current-rule-params-key`. They are the only code that knows the entry
layout. They sit in tree.lisp, not rule.lisp, for build order (POL-001):
rule.lisp compiles before tree.lisp, and calling the container's struct
accessors before its `defstruct` draws a style warning.

```lisp
(defun rule-params-key (rule)
  "The keyword under which a container keeps RULE's params entry.")

(defun rule-params (container)
  "The params entry of CONTAINER's current rule: a plist, empty when the
rule has none.")

(defun container-with-rule-params (container entry)
  "CONTAINER with ENTRY as its current rule's params entry; CONTAINER itself
when ENTRY is EQUAL to the entry it has.")
```

The comparison is EQUAL, not EQ (RV-090 F-3): a `(:replace …)` answer builds
a fresh entry, and an equal-valued one must leave the tree identical.

`container-params` stays the accessor of the whole stored value. After this
change only these four layout functions (the three above and
`current-rule-params-key`), `rebuild-container`, the tree's value comparison
and the restart codec call it.

### The stored shape, checked where it enters

The shape is one type, `params`: a plist whose keys are keywords and whose
values are plists (proper lists of even length). It is checked at the two
places a params value enters the model from outside, so the accessors never
meet a malformed one and need no fallback.

- **The `container` constructor** signals a type error for a `:params` that
  is not of that type. This covers both levels: `'(:left-max)` (an odd
  outer list) and `'(:master-stack (:left-max))` (an odd entry) are both
  refused. So is the flat form, `'(:ratio 1/3)`: its value is not a plist.
  A caller that still writes flat params is told at once.
- **The restart decoder** applies the same type, and also requires an
  entry's keys to be keywords and its values plain data (see Boundary
  conditions).

**Ownership.** The constructor copies the outer plist, as today, and now
also the spine of each entry. A caller that later modifies the list it
passed cannot change the tree, and the restart saver, which holds params by
reference, cannot see such a change. Values inside an entry are held by
reference, as flat values are today, under the tree's rule that stored
values are never modified. `container-with-rule-params` goes through the
constructor, so the same holds for an entry a handler writes.

### The REPL API and custom rules

`container` and `container-params` are exported from the REPL facade, so the
stored shape is public. After this change:

- **`:params` given to `container` is the stored value**: a plist of entries.
  `(container 'master-stack :params '(:master-stack (:ratio 1/3)) …)` sets
  the ratio. The flat form is a type error.
- **`container-params` returns every entry.** Code that wants the current
  rule's params calls `rule-params`.
- **A custom rule's function and reserve function** need no change: they
  are handed their entry. **A custom handler** that reads params calls
  `rule-params` on the container it is given, and writes with
  `container-with-rule-params`.

The facade exports `rule-params`, `rule-params-key` and
`container-with-rule-params`, and its docstring states the stored shape.

### Who reads and who writes

This diagram shows every path between the stored params and a rule's code;
its point is that each path goes through one of the two accessors.

```mermaid
flowchart LR
  stored["container-params<br/>(all entries)"]
  read["rule-params"]
  write["container-with-rule-params"]
  stored --> read
  write --> stored
  read --> rule["rule function<br/>(children params rect active)"]
  read --> reserve["reserve function<br/>(params rect style)"]
  read --> handlers["handlers<br/>(move-edge, step, beside, entry, mirror)"]
  handlers --> write
  setparam["tree-set-param"] --> write
  adjust["adjust-left-max"] --> write
```

- **Rules and reserve functions** keep their signatures (REQ-034). The
  call sites in `src/model/plan.lisp` (`container-reserve`,
  `rule-placements`) pass `(rule-params container)` where they pass
  `(container-params container)` today. A third site, `show-camera`, reads
  run-h's `:margin` through `rule-params` (added by the SL-020 merge). Every `(getf params …)` inside a rule
  is unchanged.
- **Handlers** receive the container, as today, and call `rule-params` on it.
  `move-divider` in `src/model/resize.lisp` is the one existing handler that
  reads and writes params; it moves to the two accessors.
- **`tree-set-param`** keeps its signature `(tree target key value)` and
  writes into the entry of the target's current rule.
- **`tree-set-rule`** is unchanged. It touches no entry, so a rule finds its
  params intact when the container comes back to it.
- **`group-children`** is unchanged: a new group has no params.

### Boundary conditions

- **Entries of rules no longer in use** stay until the container goes. Their
  number is bounded by the number of rules.
- **Same-named rules in different packages** share one entry on a container
  that uses both (DEC-207 accepts this).
- **Saved state: the format number goes up.** SL-017's design rules that
  every change to a saved shape bumps `+restart-state-format+`, and that a
  file of another format is discarded with a report. The params shape
  changes, so this slice bumps the number. No migration is written: the file
  bridges one restart, and a flat plist cannot be told from a plist of
  entries by its structure, so the version is the only safe boundary.
- **Saved state: filtering stays per param.** `encode-params` today leaves
  out any top-level param that is not plain data and reports it. Applied
  unchanged to entries, one value that cannot be saved would drop a rule's
  whole entry. So the encoder filters inside each entry: a param that is not
  plain data is left out and reported with its rule's key, and the rest of
  the entry is saved. A top-level value that is not a plist is filtered as
  today.
- **Saved state: the decoder checks the entry shape.** Plain data is not
  enough: `(:master-stack (:left-max))` is plain data, and reading it with
  `getf` signals. `params-problem` requires the `params` type, and for each
  entry keyword keys and plain-data values. A file that fails is refused as
  any malformed file is.
- **A bad value in a well-formed entry** is the rule's business
  (`left-count` reads a bad `:left-max` as 0); declared param schemas are
  IMP-055.

### Tests this section owes

| test | states |
|---|---|
| a rule sees only its own params | a `:ratio` written while the container is one rule is not read by another rule that uses `:ratio` (the IMP-023 failure, now a passing test) |
| params survive a rule switch | `:ratio` and `:left-max` set on a master-stack are in force again after `cycle-rule` goes round and returns (the existing `:ratio` round trip, kept, plus `:left-max`) |
| `tree-set-param` writes to the current rule | after a set, the current rule reads the value and another rule's entry is unchanged |
| a nested entry survives save and restore | a container with two rules' entries round-trips through the restart codec |
| one unsaveable param does not cost the entry | an entry holding a ratio and a function-valued param saves the ratio and reports the other |
| malformed params are refused at both levels | `container` signals a type error for an odd outer list, an odd entry and a flat param; the decoder refuses a saved `(:master-stack (:left-max))` |
| the tree does not share a caller's list | modifying the list passed as `:params`, at either level, after construction leaves the container's params unchanged |
| a file of the old format is discarded | a state file with the previous format number is reported and not restored (the existing format test, with the new number) |

The tree-literal test helper (`t/tree-literal.lisp`) keeps its form: the
plist after a rule's name is that rule's own params, and the helper stores
it under the rule's key. `(master-stack (:ratio 3/5) a b)` therefore reads
as before and builds `(:master-stack (:ratio 3/5))`, so the many literals in
the suite do not change. Its printer, `tree-form`, prints the current rule's
own entry in that place, so it stays the inverse of `tree-of` for every tree
a literal builds. A tree holding entries for other rules prints without
them. A test that needs entries for two rules builds them with
`tree-set-rule` and `tree-set-param`, or calls `container`.

The literal is the one place a flat plist is wrapped. Anything that produces
literals, the property generators included, produces the flat plist of the
form; wrapping it before the reader does stores
`(:master-stack (:master-stack (:ratio 2/5)))`, a well-formed value whose
rule reads only defaults.

Code that hands flat params straight to `container`, or writes a saved tree
form by hand, moves to the nested form; the constructor's type error finds
each one. Today those are in `t/context.lisp`, `t/chrome.lisp` and
`t/fixtures/restart-state.lisp`. The saver fixture (`t/fixtures/saver.lisp`)
needs no change: `windows-snapshot` splices its params into a tree literal,
which stores them under the rule's key, so its unsaveable param (a function)
already sits inside an entry and the per-param filter test reaches the
encoder.

One existing oracle must change with the code, or it stops measuring
anything: `divider-shares` in `t/properties.lisp` reads `:ratio` from the
top of `container-params`. Left alone it would answer 1/2 before and after
every resize, and the minimum-share property would pass without looking at
the resize. It reads through `rule-params`, and gives one share per column
that holds a window (§ The column model).

<!-- doctrine:section sec-columns -->
## The column model

Everything else in this design reads the columns through the two functions
in this section. Handlers ask about structure (which column, which end), not
about rectangles, so geometry stays a consequence of the model and an oracle
for tests (DEC-022).

### `left-count` and `master-columns`

```lisp
(defun left-count (left-max n)
  "How many of N stack children sit left of the master under LEFT-MAX: N for
:all; min(LEFT-MAX, N − 1), not below 0, for a non-negative integer; 0 for
anything else."
  (cond ((eq left-max :all) n)
        ((typep left-max '(integer 0)) (min left-max (max 0 (1- n))))
        (t 0)))

(defun master-columns (children params)
  "The columns of a master-stack with CHILDREN and its PARAMS entry, as
\(values left master right): two lists of children, in order, around the
master child. All three nil when CHILDREN is empty."
  (let* ((stack (rest children))
         (count (left-count (getf params :left-max 0) (length stack))))
    (values (subseq stack 0 count) (first children) (nthcdr count stack))))
```

A container with no children is a normal state: a blank cell's root is an
empty master-stack, and a command with no focus resolves to that root. So
`master-columns` answers three nils for it and never signals. Everything
built on it follows: the rule returns no placements, the entry handler
answers `:first` (a window entering an empty master-stack becomes its
master; § Handlers), every other handler answers nil, and the mirror and
`adjust-left-max` answer the container itself.

`left-count` is separate because three callers need the count for a stack
that does not exist yet or a cap that is not stored yet: the entry and beside
handlers ask whether a column will exist after an insertion, and
`adjust-left-max` computes a new cap from the visible count. The hop and the
mirror reach the same value through the column lengths of
`master-columns`. `master-and-stack` goes; `master-columns` replaces it.

`:left-max` is a cap, not a count. It is never repaired when windows close:
`:left-max 2` with one stack window shows a side layout, and the centred
layout returns when more windows arrive. The stored value changes only by
`adjust-left-max`, a hop, a mirror, or `tree-set-param`.

| `:left-max` | n = 0 | n = 1 | n = 2 | n = 3 |
|---|---|---|---|---|
| absent, 0, or not valid | `m` | `m │ s1` | `m │ s1 s2` | `m │ s1 s2 s3` |
| 1 | `m` | `m │ s1` | `s1 │ m │ s2` | `s1 │ m │ s2 s3` |
| 2 | `m` | `m │ s1` | `s1 │ m │ s2` | `s1 s2 │ m │ s3` |
| `:all` | `m` | `s1 │ m` | `s1 s2 │ m` | `s1 s2 s3 │ m` |

### Placement

The columns that hold a window share the width; an empty side column takes
none. With `r` the `:ratio` (default 1/2, as today) and `c` the number of
side columns that hold a window:

| c | widths |
|---|---|
| no children | no placements |
| 0 (lone master) | the master gets all of the rect |
| 1 (side layout) | master `r`, the stack column `1 − r` (today's layout when the column is the right one) |
| 2 (centred) | master `r`, each side column `(1 − r) / 2` |

The widths come from one `split-weighted` call over the columns in screen
order (left, master, right), so they sum to the rect's width exactly. Each
side column then shares its height among its windows by weight, through the
existing `share :vertical`. The master's own weight is ignored, as today.

The rule returns one placement per child in child order. Child order is
master, left column, right column, which is also the order the pieces are
computed in, so no reordering is needed.

### Moving an edge

`master-stack-move-edge` keeps its signature and its answers (DEC-028): nil
for "not my edge" so the move climbs, a rebuilt container when the edge
moved, the container itself when it cannot move.

| child | edge | answer |
|---|---|---|
| any, lone master | any | nil |
| master | `:left`, left column holds a window | the divider moves: `r` changes by `+c · delta` |
| master | `:right`, right column holds a window | the same |
| master | any other | nil |
| column window | the edge facing the master | the divider moves: `r` changes by `−c · delta` |
| column window | the outer edge | nil |
| column window | `:top`, `:bottom` | weight traded with the neighbour in the same column; nil at the column's end |

When centred the two dividers are tied: the dragged edge moves by `delta` and
the other mirrors it, so the side columns stay equal and the master's width
changes by `2 · delta`, or by less when the clamp below stops it. This holds
for a keyboard resize too: one step on a centred master changes its width by
up to twice the step.

The new ratio is clamped so that the master and each side column keep at
least `*minimum-share*` (`m`) of the width:

```
r' = clamp(r ± c·delta,  min(r, m),  max(r, 1 − c·m))
```

The `min` and `max` keep today's rule that a side already under the floor may
grow but never shrink. With `c = 1` this is exactly today's `move-divider`.
When `r' = r` the handler answers the container itself. `move-stack-edge`
becomes a trade within the child's own column and is otherwise unchanged:
`trade-edge` runs over that column's windows alone, so the floor is a share
of the column's height, which is the height the window is published at.

### Invariants

- The left column followed by the right column is the stack, in order; the
  master is the first child. Columns are a reading of the child list and are
  never stored.
- With `:left-max` absent or 0 every placement equals today's.
- An integer `:left-max` never empties the right column while a stack window
  exists. Only `:all` gives master-right.
- The placements tile the rect: widths sum to its width, and each column's
  heights to its height.
- When centred, the side columns have equal width after every edge move.
  This is a statement about the rule's exact rational placements. The plan
  rounds each edge to a whole pixel afterwards (`round-rect`, halves to
  even), so a published width is within one pixel of its exact width and
  published side columns may differ by up to two pixels. At origin 0, width
  101 and ratio 50/101 the exact widths 25½, 50, 25½ publish as 26, 50, 25.
  Nested at origin 67½, exact widths 51, 168, 51 publish as 50, 168, 52.
  The rounded rects still tile the area; that is the plan's existing
  guarantee, not this rule's. A one-pixel bound needs a different rounding
  in the plan, which is outside this slice (IMP-100).

### Tests this section owes

| test | states |
|---|---|
| the right column fills first | with an integer cap and one stack window the master is on the left; a second stack window makes the layout centred |
| `:all` puts the master on the right | every stack window is left of the master, for any stack size |
| a cap survives a shrinking stack | windows close until one stack window is left and return; the centred layout returns with the same left count |
| a value that is not a cap reads as 0 | a negative, fractional or symbolic `:left-max` gives the master-left layout |
| centred widths | master `r`, side columns equal, the three tiling the rect |
| the default layout is unchanged | with no `:left-max`, placements equal those of the current rule for the same tree |
| a lone master fills the rect | whatever the cap |
| an empty container has no columns | `master-columns` answers three nils and the rule no placements, whatever the cap |
| exact symmetry, rounded tiling | at a width that does not divide evenly the rule's side columns are exactly equal, and the plan's rounded rects tile the area with side widths at most two pixels apart, at an integer origin and nested at a half-pixel origin |
| a centred master's edge moves both dividers | away from the floor, either master edge, or a column window's inner edge, changes the master's width by twice the delta and leaves the side columns equal |
| the floor holds for every column | an edge move stops when the master or a side column reaches `*minimum-share*`; a move that would shrink a side column already at, or already under, the floor leaves it as it was |
| outer edges climb | a column window's outer edge is answered nil |
| weight trades stay in the column | the bottom window of the left column has no `:bottom` edge to move, though the right column's first window follows it in the child list |

<!-- doctrine:section sec-handlers -->
## Handlers

A rule answers four direction questions about its own container: *step*
(where does this child go when it moves towards a side), *beside* (where does
a newcomer placed on a side of this child go), *entry* (where does a window
arriving from outside go) and *move-edge* (§ The column model). This section
gives master-stack's answers to the first three, and its mirror. All of them
read `master-columns` and nothing else about the layout.

In the tables, `m` is the master, `a` the left count, and `n` the number of
stack children. "Facing side" is the side of a column window that faces the
master: `:right` in the left column, `:left` in the right column.

### Step

| child | side | answer |
|---|---|---|
| any, no stack | any | nil |
| master | towards a side column that holds a window | `(:swap P)`, P the `entry-predecessor` of that column under the move's inputs: by default the child holding the most recently focused window, else the column's first; under `:entry-policy :last`, the column's last |
| master | any other | nil |
| column window | its facing side | `(:swap m)` |
| column window | its outer side | nil |
| column window | `:top` or `:bottom`, a neighbour that way in its column | next to that neighbour, as today |
| column window | `:top` at the column's top, `:bottom` at its bottom | a hop when one is allowed, else nil |

A nil answer means "not in this container": `tree-move` then climbs, as
today. With `:left-max` 0 the table gives today's answers exactly.

The table is the handler's answer. What `tree-move` does with an answer that
names a container is a separate rule, below, and the guarantees in this
section are stated for moves between window children.

A swap with the master changes no column's size, so `:left-max` is untouched.

### A step that names a container enters it

This is the tree's existing rule, kept: no handler tests whether a sibling
is a container, and `take-step` enters one when a step names it. It matters
more here because the master slot may hold a container.

With `m` a container, `(:swap m)` does not exchange places. The moving
window leaves its column and enters `m`, at the position `m`'s own entry
handler gives for that direction. For `(m L R)` centred with
`m = (share-v m1 m2)`, moving `L` `:right` gives `((share-v m1 L m2) R)`:
the left column is now empty, so the master is on the left.

The same holds for a master moving towards a column whose entry predecessor
is a container, and for a column window stepping onto a container above or
below it. When it is the master that leaves, the next child becomes the
master: from centred `(M L (share-v R1 R2))`, moving `M` `:right` gives
`(L (share-v R1 M R2))`, with `L` now the master.

So a move that enters a container, like one that climbs out of the
master-stack, takes a child away, and the columns are read again from what
is left. Such a move can empty a column and can change the master.

The alternative, exchanging whole children when the target is a container,
was not taken: a container in the master slot could then not be entered by a
directional move at all, and master-stack would differ from every other rule
on what "move towards a container" means. To swap a window with a container
master, select the container and move it.

### The hop

A hop moves a window from the top of one side column to the top of the other,
or from the bottom to the bottom: a ring around the master.

```
 :top at the top of the right column        :bottom at the bottom of the left

 ┌──┬─────┬──┐      ┌──┬─────┬──┐           ┌──┬─────┬──┐      ┌──┬─────┬──┐
 │L1│     │R1│      │R1│     │R2│           │L1│     │R1│      │L1│     │R1│
 ├──┤  m  ├──┤  →   ├──┤  m  │  │           ├──┤  m  │  │  →   │  │  m  ├──┤
 │L2│     │R2│      │L1│     │  │           │L2│     │  │      │  │     │L2│
 │  │     │  │      ├──┤     │  │           │  │     │  │      │  │     │  │
 └──┴─────┴──┘      │L2│     │  │           └──┴─────┴──┘      └──┴─────┴──┘
                    └──┴─────┴──┘
 (m L1 L2 R1 R2), k 2  →  (m R1 L1 L2 R2), k 3     (m L1 L2 R1), k 2  →  (m L1 R1 L2), k 1
```

**A hop is allowed** when the other column holds a window and the window's own
column holds at least two. Otherwise the answer is nil and the move climbs.
So a hop never empties a column and never creates one, and a side layout
behaves as today.

**The result** is a new child order and a new cap: the child moves to the
same end of the other column, and `:left-max` becomes the *visible* left count plus one
(a hop into the left column) or minus one (out of it). The new value is
computed from the visible count, not from the stored cap, so a cap larger
than the visible count cannot make the hop a no-op. A hop always stores an
integer. The moving child keeps its weight.

The handler answers `(:replace CHILDREN ENTRY)` (DEC-205): the parent's
children in their new order, and the rule's params entry with the new
`:left-max`. No answer that names a sibling can carry the param change.

### `tree-move` and `(:replace CHILDREN ENTRY)`

`tree-move` gains one branch. This flowchart shows where it sits among the
existing outcomes of a step answer.

```mermaid
flowchart TD
  ask["step handler of the parent"] --> q{answer}
  q -- "nil" --> climb["climb-beside, else wrap-root (unchanged)"]
  q -- "(:replace CHILDREN ENTRY)" --> guard{"CHILDREN are the parent's<br/>children, each once?"}
  guard -- yes --> build["the parent with CHILDREN and,<br/>for its rule, ENTRY"]
  guard -- no --> err["error: the handler lost or duplicated a child"]
  q -- "any other" --> step["take-step (unchanged)"]
  build --> replant["replant"]
  step --> replant
  climb --> norm["normalise once"]
  replant --> norm
```

The answer carries only what a step may change. `tree-move` builds the
container itself, with `replace-children` and `container-with-rule-params`,
so the parent's id, its rule and the entries of its other rules cannot be
wrong: the handler never states them. That matters because a cell does not
check that container ids are unique.

One guard remains: CHILDREN must be the parent's children, each once, in any
order. A hop reorders, so the ordered comparison `same-members-p` would
refuse every hop; the guard is a new list helper, `same-set-p`, beside it in
`src/model/lists.lisp`. A failure is an error: the handler has a bug.

ENTRY is required: an answer without it signals. It may be nil, which
gives the rule an empty entry.

`(:replace …)` is valid only as a step answer. `take-step`, beside and entry
never see it.

### Entry and beside the master: one rule

A window that enters the container from one side, and a newcomer placed
beside the master on one side, are the same question: *the window comes to
the master's side S; where does it go?*

> It joins the top of S's column if that column will hold a window once the
> newcomer is in. Otherwise it becomes the master.

One function answers it for both handlers:

```lisp
(defun column-top (container side)
  "The container position that puts a newcomer at the top of CONTAINER's
column on SIDE (:left or :right) of the master, or nil when that column
will not exist once it is in.")
```

With `a′ = (left-count left-max (1+ n))`, the left count after the insertion:

| side | the column will exist when | position |
|---|---|---|
| `:left` | `a′ ≥ 1` | after the master (stack index 0) |
| `:right` | `a′ < n + 1` | after the child at index `a′` of the children (stack index `a′`) |

- **Entry.** A window travelling `:right` arrives on the master's left, and
  one travelling `:left` on its right. The answer is `(column-top …)`, else
  `:first` (it becomes the master). A window travelling `:top` or `:bottom`
  lands `:last`, as today. An empty container answers `:first`.
- **Beside the master**, `:left` or `:right`: `(column-top …)`, else
  `(:before m)`. `:top` and `:bottom` answer nil, so the master and the
  newcomer are grouped and the master slot holds a container, as today.

What each layout gives, the newcomer written `x`:

| layout | from the left (travelling `:right`, or beside `m` `:left`) | from the right |
|---|---|---|
| master-left `(m a b)` | `x` becomes master: `(x m a b)` | top of the stack: `(m x a b)` |
| centred, `k` 1, `(m a b c)` | top of the left column: `(m x a b c)`; `a` overflows to the top of the right column | top of the right column: `(m a x b c)` |
| master-right, `:all`, `(m a b)` | top of the stack: `(m x a b)` | `x` becomes master: `(x m a b)` |
| lone master `(m)`, integer `k` | `x` becomes master: `(x m)` | `(m x)` |
| `k` 1, one stack window `(m a)` | left column appears: `(m x a)` | `(m a x)`: `x` on the right, `a` moves left to fill the cap |

**One answer differs from today's.** A window travelling `:left` into a
master-left stack lands at the top of the stack; today it lands at the
bottom. The top is the same rule for both columns and makes master-right the
exact mirror of master-left.

### Beside a column window

`:top` answers `(:before s)` and `:bottom` `(:after s)`; `:left` and `:right`
answer nil, so the two are grouped. This is today's answer.

### The cap decides, not the position

Beside and entry answer positions only; they never change `:left-max`. The
columns are then read from the new child list, so two effects follow. Both
are consequences of `:left-max` being a cap, and both are intended.

- **A full column overflows.** Inserting into a left column that is at its
  cap pushes its bottom window to the top of the right column. A newcomer
  placed *below* the bottom window of a full left column is therefore itself
  the window that overflows.
- **A cap with room fills first.** When the cap exceeds the visible left
  count (only possible while the right column holds at most one window), the
  next insertion anywhere grows the left column by one: the stack child that
  lands at the boundary moves left. The last row of the table above is this
  case.

To change how many windows sit on the left, use `adjust-left-max` or a hop.

### Mirror

`rule-traits` gains a slot, `mirror`: the name of a function from container
to container, or nil for the default (DEC-209).

```lisp
(defun rule-mirror (rule)
  "The name of the mirror function of the symbol RULE: its trait, else
CONTAINER-MIRRORED.")

(defun rule-mirrored (container)
  "CONTAINER mirrored as its rule says.")
```

`container-mirrored` (reverse the children) stays as it is and stays
exported; it is the default, and what every rule but master-stack uses.

`master-stack-mirror` swaps the columns and keeps the master:

| before | after |
|---|---|
| children `(m L… R…)` | `(m R… L…)`, each column in its own order, weights travelling with the children |
| left column empty, right not | `:left-max :all` |
| right column empty, left not | `:left-max 0` |
| both hold a window | `:left-max` = the old right count |
| lone master, or no children | the container itself |

Mirroring twice restores the visible layout. It need not restore the stored
cap: a cap larger than the visible left count is replaced by a value that
describes what is on screen.

### Invariants

- Swap, in-column step, hop and mirror keep the set of children.
- A hop and a mirror keep the master. A swap with the master exchanges it
  with one child and moves nothing else.
- A step between window children (swap, in-column step, hop) never changes
  the number of columns that hold a window.
- A move that takes a child out of the container, by entering a child
  container or by climbing, guarantees none of the three above: the columns
  and the master are whatever the remaining children give.
- Only `(:replace …)` and the mirror write `:left-max` here.
- With `:left-max` absent or 0, every answer equals today's except entry
  travelling `:left` (top, not bottom).

### Tests this section owes

| test | states |
|---|---|
| a column window swaps with the master on its facing side | from either column; the columns keep their sizes |
| a centred master swaps into the column it moves towards | with the window most recently focused there |
| the entry policy picks the swap partner | under `:entry-policy :last` the master swaps with the column's last window, though another was focused more recently |
| a move towards a container master enters it | `tree-move` of a column window towards a master that is a container puts the window inside that container; the master's container stays the first child, and a column that lost its only window is gone |
| a master that enters a column's container hands over | from `(M L (share-v R1 R2))`, moving `M` `:right` puts it inside the container and `L` becomes the master |
| outer sides climb | a left-column window moving `:left` leaves the container as it would leave a share-h |
| a hop keeps the end | top goes to top, bottom to bottom, in both directions; the left count changes by one |
| the same move again undoes a hop | after a hop the window is at the same end of the other column, so repeating the move hops it back; children and visible columns are restored. (The opposite move steps it along the new column.) |
| a hop never empties or creates a column | at a column's last window the handler answers nil, so the move climbs; in a side layout the stack's ends are answered nil as today |
| a hop steps from the visible count | with a cap above the visible count, a hop out of the left column still moves the window to the right column |
| a `(:replace …)` that loses a child is an error | a test rule whose step answers a child list missing a child |
| a hop keeps the container's identity | its id and its rule are the same after a hop, and another rule's params entry is unchanged |
| entry from each side, in each layout | the rows of the table above |
| entry and beside-the-master agree | for every layout and side, the newcomer's place is the same by either route |
| the master slot may hold a container | beside the master `:bottom` groups it; the group is the first child and is placed as the master |
| overflow keeps the cap | inserting into a full left column moves its bottom window to the top of the right column; `:left-max` is unchanged |
| mirror keeps the master and each column's order | and the left count becomes the old right count |
| mirror twice restores the layout | including from master-left and master-right |
| mirror of a rule without the trait reverses | share-h and overlay, as today |
| nothing signals on an empty container | step, beside, entry and mirror on a blank cell's root |

<!-- doctrine:section sec-commands -->
## Commands and the new-window policy

### `adjust-left-max`

The command moves the master one column-step: `+1` takes one more stack
window to its left, `−1` one fewer. From master-left, repeated `+1` passes
through every centred split and ends at master-right.

**The edit** is a pure function in the model:

```lisp
(defun left-max-adjusted (container delta)
  "CONTAINER, a master-stack, with its left count moved by DELTA and stored
as :left-max; CONTAINER itself when nothing changes or it has no stack.")
```

It lives in `src/model/builtin-rules.lisp`, beside `left-count`, which it
uses and which tree.lisp cannot see (build order, POL-001).

With `v` the visible left count and `n` the stack size:

```
v′ = clamp(v + delta, 0, n)
CONTAINER unchanged  when v′ = v   (the stored cap is kept)
:left-max ← :all     when v′ = n   (n > 0)
          ← v′       otherwise
```

When v′ = v the stored cap stays, whatever it is: a cap is never repaired
(§ The column model). DELTA may be any integer, 0 included; the clamp
bounds it.

Stepping from the visible count means a stored cap larger than the stack
never needs several presses. Storing `:all` at the top keeps the master on
the right as the stack grows. With one stack window the command flips the
master between left and right.

**The target** is the nearest master-stack at or above the selection's
container (DEC-208). This departs from the usual rule that a container
command acts on the selected container (DEC-073), because with a container in
the master slot the selected container is that inner one, where `:left-max`
means nothing.

`edit-through-selection` in `src/model/selection.lisp` resolves the selected
container's lineage and applies a function to its first container. It gains
an optional predicate: the function is applied to the first container of that
lineage that satisfies it, and the tree and selection are unchanged when none
does. The selection is kept by the existing rule. `adjust-left-max` passes
"the rule is master-stack"; every other command passes nothing and behaves as
today.

**The command** takes the delta, parsed by a new `delta` parameter type in
`src/commands/commands.lisp` that admits any integer; `shape-mode` binds `period` to `+1` (master
rightwards) and `comma` to `−1`. Both keys are free there: the mode binds
only `Super+period` and `Super+comma`.

### `mirror`

The command applies `rule-mirrored` (§ Handlers) where it applies
`container-mirrored` today. Its target is unchanged: the selected container.
On a blank cell, with no focus, that is the empty root, and the result is the
root itself.

### `:first-in-focused`

A new value of the new-window policy: the new window becomes the first child
of the container that holds the anchor tile (the focused tile, or the tile
focused before a float). In a master-stack that is the master, which is
REQ-009's third criterion. It is not specific to master-stack: in any
container, the newcomer goes first.

| piece | change |
|---|---|
| `new-window-policy` type (`src/model/tree.lisp`) | gains `:first-in-focused` |
| `policy-position` | `:first-in-focused` gives `(:first-in FOCUSED)`, or `:first` when there is no anchor. A live hint still wins. |
| `tree-insert` | `(:first-in OTHER)` places the window `:first` in the container holding OTHER |
| `resolve-position` | unchanged: a position naming an absent OTHER becomes `:last` |
| `*new-window-policy*` docstring | lists the value |

The insert goes straight to `:first`; it does not ask the entry or beside
handler, because "first child" is a statement about the tree, not about a
direction.

**Saved state.** The restart decoder checks a saved policy with
`(typep policy 'new-window-policy)`, so extending the type is the whole
change there. This slice adds the round-trip test and so closes CHR-024 (the
chore that tracked this between SL-017 and SL-019).

### Tests this section owes

| test | states |
|---|---|
| `+1` walks left to right | from master-left, repeated `+1` gives each centred split in turn and then master-right; `−1` walks back |
| reaching every stack window stores `:all` | and a window added afterwards joins the left |
| one press from a stale cap | with a cap above the stack size, one `−1` changes the visible layout |
| no stack, no change | a lone master and an empty root answer the same container |
| the command finds the master-stack from inside the master slot | focus in a container that is the master; the outer container's left count changes |
| no master-stack above, no change | tree and selection are the same objects |
| the selection survives | the selected level is the same after the command |
| `mirror` on a master-stack keeps the master | through the command, with the selection kept |
| `:first-in-focused` makes the newcomer the master | focus anywhere in a master-stack |
| `:first-in-focused` in a nested container | the newcomer is first in the inner container, not the root |
| no anchor falls back to `:first` | an empty tree |
| a hint still wins | a hint on the anchor places the window beside it |
| the policy survives a restart | a context with `:first-in-focused` round-trips through the codec |

Command tests bind their own keys and set their own policy (STD-001); none
reads the shipped keymap or the default `*new-window-policy*`.

<!-- doctrine:section sec-impact -->
## Code impact and governance

### Code impact

| path | change |
|---|---|
| `src/model/rule.lisp` | `rule-traits` gains `mirror`; `rule-mirror` |
| `src/model/lists.lisp` | `same-set-p` |
| `src/model/builtin-rules.lisp` | `left-count`, `master-columns` replace `master-and-stack`; `master-stack` places three columns; master-stack's traits name its mirror; `left-max-adjusted` (beside `left-count`, for build order) |
| `src/model/resize.lisp` | `move-divider (container factor delta)`, a signed column factor (`master-stack-move-edge` chooses side and sign), over columns with the clamp of § The column model, through the params accessors; `move-stack-edge` trades within a column |
| `src/model/direction.lisp` | `master-stack-step` with the hop; `column-top`; `master-stack-beside`, `master-stack-entry`; `master-stack-mirror`; `tree-move`'s `(:replace …)` branch |
| `src/model/tree.lisp` | the `params` type, checked and copied two levels deep by the `container` constructor; `rule-params-key`, `current-rule-params-key`, `rule-params`, `container-with-rule-params` (here, not rule.lisp, for build order: POL-001); `tree-set-param` writes the current rule's entry; `rule-mirrored`; `new-window-policy`, `policy-position`, `tree-insert` for `:first-in-focused` |
| `src/model/selection.lisp` | `edit-through-selection` takes an optional predicate; `selection-in-tree` answers SELECTION itself when its tree is already TREE |
| `src/model/plan.lisp` | `container-reserve`, `rule-placements` and `show-camera` read through `rule-params` |
| `src/model/restart-state.lisp` | `+restart-state-format+` goes up; `encode-params` filters inside an entry; `params-problem` requires each entry to be a plist |
| `src/commands/commands.lisp` | `adjust-left-max` and its `delta` parameter type; `mirror` applies `rule-mirrored`; two `shape-mode` bindings |
| `src/wm/cell.lisp` | `*new-window-policy*` docstring |
| `src/packages.lisp` | exports; the REPL docstring states the params shape and the fresh-image line |
| `t/rules.lisp`, `t/direction.lisp`, `t/tree.lisp`, `t/commands.lisp`, `t/properties.lisp`, `t/restart-state.lisp`, `t/selection.lisp` | the tests each section owes; flat params given to `container` move to the nested form (tree literals do not change); `divider-shares` reads through `rule-params`; `below-floor-p` fails any share that ends under both its old value and the floor |
| `t/tree-literal.lisp` | the literal's plist is stored under its rule's key; `tree-form` prints the current rule's entry |
| `t/context.lisp`, `t/chrome.lisp`, `t/fixtures/restart-state.lisp`, `t/restore.lisp` | flat params given to `container`, or written in a saved form, move to the nested form |
| `t/layers.lisp` | export-layer lists gain `rule-params`, `adjust-left-max`, the mirror trait |
| `t/plan.lisp` | column placement tests |
| `t/lists.lisp` | `same-set-p` tests |
| `t/fixtures/answers.lisp` | the answer reader learns `(:replace CHILDREN ENTRY)` |
| `README.md` | keys for `mirror` and `.` / `,` |
| `t/fixtures/rules.lisp` | a helper that builds a master-stack from its three columns, so tests state columns and not child lists with a cap |

The fixture is the one new shared helper (STD-003: one helper per idea). It
takes a left list, a master and a right list and answers the tree literal of
the master-stack with the `:left-max` that shows them, its params the flat
plist of a literal (§ Rule-owned params), so it composes with `tree-of` and
`handler-answer` and the handler tests read as the tables in this design do.

### Governance applied

| source | how it binds here |
|---|---|
| ADR-003 (pure decisions below, thin appliers above) | every new decision is a pure model function; the commands only resolve a target and apply one |
| ADR-004 (stored tree with rules, derived geometry) | columns are derived from the child list and one param; nothing new is stored but `:left-max` |
| DEC-022 (handlers read structure, not rects) | handlers read `master-columns`; rects appear only in placement and tests |
| DEC-028 (move-edge answers: nil, container, the same container) | kept for move-edge; `(:replace CHILDREN ENTRY)` is a different, tagged answer |
| REQ-034 (rule signature) | unchanged |
| POL-001 (zero warnings), POL-002 (default-perturbation run green) | gates in § Verification |
| STD-001, STD-002, STD-003 | tests supply their own config, state behaviour, and share one new fixture |

### For reconcile (not decided here)

- REQ-035 and SPEC-002's step-answer table: `(:replace CHILDREN ENTRY)`.
- DEC-024 note: the answer vocabulary is extended; "no new params for
  master-stack" is superseded.
- DEC-028 note: the same-container answer is move-edge's only.
- DEC-161: amended by DEC-209.
- ADR-004 §2 and CPT-003: the trait list gains `mirror`; ADR-004 and
  CPT-002: params are per-rule entries.
- SPEC-002's rule table: the master-stack line, including entry travelling
  `:left`.
- DEC-017, DEC-011, DEC-073 notes: edges, `shape-mode` bindings, the
  DEC-208 exception.
- SL-017's design: the format number and the per-param filter inside an
  entry.
- REQ-009: its three criteria covered. CHR-024: closed. IMP-023, IMP-080:
  done. IMP-026 F-21: absorbed.

### Assumptions and open points

- The entry answer for a window travelling `:top` or `:bottom` stays `:last`.
  With columns that is the bottom of the right column (of the left, under
  `:all`). Nothing in the inquiry asked for more.
- Entry overflow is the user's choice "for now" and may change; it is
  confined to `column-top` and the cap.
- No open question blocks this design.

<!-- doctrine:section sec-verification -->
## Verification

### Unit tests

Every behaviour in this design is a pure function of a tree, so every test
this design owes is a unit test over tree values, listed under "Tests this
section owes" in §§ Rule-owned params, The column model, Handlers, and
Commands and the new-window policy. They assert outcomes a user could see
(which column a window is in, which window is the master, what a rule
reads), not the shape of an answer (STD-002).

Geometry is the oracle where it is the behaviour (placement, edge moves) and
the columns are the oracle elsewhere.

### Properties

Four properties over generated master-stack trees. `random-params` in
`t/properties.lisp` gains `:left-max` values, including `:all` and caps above
the stack size. It still writes the flat plist of a tree literal, which the
literal reader wraps (§ Rule-owned params). Each property that generates
master-stack trees counts its trials that place a centred layout, and the
step property its hops, and fails when either count is zero. The oracles
`sharing-weights` and `divider-shares` there read the columns: weights are
shared within a column, so `sharing-weights` answers one weight list per
side column that holds a window (the master is in none of them; share-h and
share-v answer their single list), and `changed-container-defect` applies
`below-floor-p` to the shares of each list in turn. `divider-shares` answers
one share per column that holds a window, master included.

The existing property "handlers agree with geometry"
(`step-geometry-defects`) reads the second element of every step answer as
a sibling and hands the rule the raw `container-params`. Both change: the
rule gets `rule-params`, and a `(:replace CHILDREN ENTRY)` answer is checked
by its result: placed with those children and that entry, the moved window's
tile is in the other column, at the end the move was made towards.

| property | states |
|---|---|
| columns partition the stack | left then right is the stack, in order, for every cap and size |
| edits keep the windows | any sequence of directional moves, `adjust-left-max` and mirror keeps the tree's set of windows |
| local steps keep the master and the columns | in a master-stack whose children are all windows, a hop or a mirror keeps the master, and a swap, in-column step or hop keeps the number of columns that hold a window |
| the floor holds | after any edge move every column that holds a window has at least `*minimum-share*`, or has not shrunk (the existing property, now measuring through `rule-params`; its predicate `below-floor-p` changes from "was above the floor, is below it" to "is below both the floor and its old value", so a shrink from the floor or from under it fails) |

### No headless case

No end-to-end case is added. Nothing here crosses the protocol boundary:
the commands call pure edits through the existing selection path, which the
existing headless cases already cover, and the plan is published as before.

### Gates

- `just` test suite green, run in a fresh `nix develop`.
- Zero compiler warnings in orrery's own code (POL-001).
- The default-perturbation run green (POL-002): the new bindings and the new
  policy value must not make any test depend on a shipped default.

### Evidence that changes

- REQ-009: criteria 1 (position), 2 (adjustable width, now for three
  columns) and 3 (newcomer becomes master) each have a named test.
- The IMP-023 failure exists as a passing test.
- The `:ratio` round trip through `cycle-rule` stays, with `:left-max`
  beside it.

