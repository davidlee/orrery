<!-- doctrine:section sec-ids -->
## Overview

Windows and containers get ids: short names that outlive a tree edit and can
be used outside the process. Today nothing names a container. Trees are
immutable values (ADR-004), so an edited container is a new object, and `eq`
identity does not survive the edit. A window keeps `eq` identity inside the
process, but nothing outside can name it.

This slice builds the names and one consumer of them. It does not build the
things that will use them most: contexts (SL-010), the state feed (IMP-008)
and external commands (QUE-002).

What changes:

- A container carries an id. An edit that keeps the container keeps its id; a
  new group gets a new one; a container that collapses or empties loses its
  id with it (DEC-087).
- A window carries an id from the moment river announces it (DEC-092).
- The WM owns one **minter**: a function that returns a new id on each call
  and never returns the same id twice in a session (DEC-085).
- A tab bar's chrome key becomes its container's id (DEC-088). This is the
  one consumer inside the process, and the end-to-end proof that an id
  survives edits.

The layering (ADR-003) decides where each part lives. L1, the model layer, is
pure and holds no WM state, so an L1 edit cannot mint. An L1 edit makes a new
container with no id. L2, the WM layer, owns the minter. The cell is the one
place where a tree enters WM state, and it fills the empty ids there
(DEC-084).

The diagram shows where an id comes from and where it is read.

```mermaid
flowchart TB
  subgraph L2["L2: WM layer"]
    WM["wm<br/>owns the minter"]
    AW["announce-window<br/>makes the window with an id"]
    Cell["cell<br/>holds the same minter"]
    ET["make-cell, edit-tree<br/>stamp every tree they store"]
    Raise["raise-screen-chrome"]
  end
  subgraph L1["L1: model layer (pure)"]
    Edits["tree edits<br/>new group has no id"]
    Stamp["stamp-ids (tree, minter)<br/>fills empty ids"]
    Find["find-container (tree, id)"]
    Bar["bar-item<br/>key = (:bar id)"]
  end
  WM -->|mint| AW
  WM -->|"gives minter at make-cell"| Cell
  Cell --> ET
  ET -->|"calls, then"| Edits
  ET -->|"calls with the cell's minter"| Stamp
  Stamp -->|"stamped tree"| Bar
  Bar -->|"desired chrome, in plan order"| Raise
```

Two edges need a note. `edit-tree` calls the edit first and `stamp-ids`
second, so an id is never visible to the edit that creates its container.
`bar-item` reads the id from a plan's container, so a plan must come from a
stamped tree; § Chrome states that rule.

<!-- doctrine:section sec-overview -->
## Boundaries and sequencing

### Scope

In scope: the id slot and its rules in `src/model/tree.lisp`; the minter in
`src/model/ids.lisp`; the cell and the WM holding it; the window id; the
tab-bar key and the raise step; `find-container`.

Out of scope:

- Context ids and derived keys. A cell's key is (context-id, output-key) and
  a membership's key is (cell, window-id) (RFC-001 recommendation 2). SL-010
  builds them.
- `window-by-id`: it waits for its first consumer, the control interface
  (DEC-086).
- The selection naming its container by id. SL-008's selection stays
  positional (DEC-064, DEC-069, DEC-083).
- A readable tree display with ids (IDE-009).

### Sequencing

The code lands after SL-008. SL-007 and SL-008 both rewrite
`src/model/tree.lisp` and `src/model/chrome.lisp`. This design uses the names
those two designs fix: `reorder-window`, `insert-at`, `insert-beside`,
`edit-lineage`, `container-with-rule`, `raise-screen-chrome`, `bar-key`.

<!-- doctrine:section sec-01 -->
## Ids and the minter

### The id

An id is opaque to L1: nil or any object, compared with `equal` (DEC-090). L1
treats windows the same way (`tree-window`). Only the minter knows the
format. The WM's minter returns 7-character strings; a test's minter counts
in integers.

`container` gains one slot. The struct loses its copier, because a copy would
give two containers the same id.

```lisp
(defstruct (container
            (:copier nil)
            (:constructor container
                (rule &key id
                        ((:params params-argument))
                        ((:children children-argument))
                 &aux (params (copy-list params-argument))
                      (children (copy-list children-argument)))))
  "… ID names the container across edits: nil until a cell stamps it."
  (id nil :read-only t)
  (rule nil :type symbol :read-only t)
  (params nil :type list :read-only t)
  (children nil :type list :read-only t))
```

The default struct printer shows the slot. This slice adds no `print-object`
method (DEC-090).

### An id is meaningful only on a cell's tree

A tree that L1 builds or edits may hold containers with no id. A tree that a
cell stores never does. Every reader of `container-id` outside the cell and
its consumers must accept nil. In this slice there is one reader, `bar-key`,
and it refuses nil (§ Chrome).

### stamp-ids

`stamp-ids` is a pure function of a tree and a minter, in
`src/model/tree.lisp`. It gives an id to each container that has none and
shares every subtree it does not change.

```lisp
(defun stamp-ids (tree mint)
  "TREE with an id from MINT, a function of no arguments, on each container
that has none: a container before the containers inside it, in order. TREE
itself when no container lacks an id."
  (let ((id (or (container-id tree) (funcall mint)))
        (children (mapcar (lambda (child)
                            (let ((item (child-item child)))
                              (if (container-p item)
                                  (reitem child (stamp-ids item mint))
                                  child)))
                          (container-children tree))))
    (rebuild-container (replace-children tree children) :id id)))
```

`rebuild-container` gains an `:id` key that defaults to the container's own
id, and returns its argument when no slot would change. That one change makes
"keep the id" the default for every edit (§ Identity across edits) and makes
`stamp-ids` return its input by `eq` when it has nothing to do. SPEC-002
requires that of an edit that changes nothing, and SL-008's selection relies
on it (DEC-069, DEC-083).

```lisp
(defun rebuild-container (container &key (id (container-id container))
                                      (rule (container-rule container))
                                      (params (container-params container))
                                      (children (container-children container)))
  "CONTAINER with the given slots replaced; CONTAINER itself when none differs."
  …)
```

The order is fixed: a container is stamped before the containers inside it,
and siblings in order. A counting minter therefore gives predictable ids, and
tests depend on that (§ Verification).

Cost: one walk of the tree for each edit. A tree has tens of nodes.

### The minter

A minter is a function of no arguments that returns an id it has not returned
before. It closes over the set of every id it has issued; the set only grows
(DEC-085). It lives in `src/model/ids.lisp`, beside `nanoid`.

```lisp
(defun make-minter (&optional (generate (random-id-generator)))
  "A function of no arguments. Each call returns an id made by GENERATE, a
function of no arguments, that this minter has not returned before."
  (let ((issued (make-hash-table :test 'equal)))
    (lambda ()
      (loop for id = (funcall generate)
            unless (gethash id issued)
              do (setf (gethash id issued) t)
                 (return id)))))

(defun random-id-generator ()
  "A function of no arguments that returns a nanoid, drawn with a random
state seeded from the system."
  (let ((state (make-random-state t)))
    (lambda () (nanoid :random-state state))))
```

Three points:

- **One namespace.** Windows, containers and, later, contexts draw from the
  same minter. An id alone identifies its thing.
- **No reuse.** An id never leaves the set, so it never names two things in
  one session. A snapshot or a feed consumer may hold an id after its thing
  has gone.
- **The seed.** SBCL starts every image with the same `*random-state*`.
  Without `(make-random-state t)` every session would mint the same ids in
  the same order.

`make-minter` replaces `mint-id` from the `nanoid` workspace. `mint-id` took
a caller's `taken-p`; the minter owns that test now, and `mint-id` has no
other caller. `nanoid` and `+id-alphabet+` come in unchanged.

The set holds no objects, so it answers "is this id taken?" and nothing else.
§ Lookup covers "which thing has this id?".

If ids are ever read from outside the session, for example on a restart, the
minter must gain an operation that adds them to the set. Nothing in this
slice needs it.

### The cell holds its minter

A cell is given its minter when it is made and uses it for every tree it
stores (DEC-084).

```lisp
(defstruct (cell (:conc-name cell-%)
                 (:predicate nil)
                 (:constructor make-cell
                     (&key (minter (error "A cell needs a minter."))
                           ((:tree tree-argument) (container (first *rules*)))
                           (plan (make-plan))
                      &aux (tree (stamp-ids tree-argument minter)))))
  minter tree plan (hint nil))

(defun edit-tree (cell function)
  "Replace CELL's tree with the result of calling FUNCTION on it, stamped with
CELL's minter; return the new tree. The only writer of the tree."
  (setf (cell-%tree cell)
        (stamp-ids (funcall function (cell-%tree cell)) (cell-%minter cell))))
```

`edit-tree` keeps its signature, so its four callers do not change.

The WM takes its minter as an initarg and builds its default cell from it.
The cell can no longer come from a slot initform, because an initform cannot
read another slot.

```lisp
(minter :initarg :minter :initform (make-minter) :reader wm-minter
        :documentation "Returns a new id on each call: every window and
container id in the session comes from it.")
(cell :initarg :cell :reader wm-cell …)

(defmethod initialize-instance :after ((wm wm) &key (cell nil cell-p))
  (declare (ignore cell))
  (unless cell-p
    (setf (slot-value wm 'cell) (make-cell :minter (wm-minter wm)))))
```

**Contract, not checked.** A tree enters a cell at two points: as `make-cell`'s
`:tree`, and as the result of an `edit-tree` function. At both it must meet
two conditions:

1. **Provenance.** Each id is empty or came from that cell's minter.
2. **One occurrence.** No id is on two containers of the tree.

`stamp-ids` fills empty ids and checks neither condition. A tree that breaks
one is a caller's error, in the same way as a tree that holds a window twice
(`lineage`; REQ-025 criterion 4).

- *Provenance* cannot break in this slice: L1 makes containers without ids,
  and every stored tree was stamped by the same minter. Whoever passes `:cell`
  to the WM must build that cell with the WM's minter. Only the test fixture
  does this (§ Verification).
- *One occurrence* can be broken by a hand-written function. Containers are
  values, and `rebuild-container` keeps the id, so an old version and a new
  version of one container carry the same id. A function that keeps the old
  version and returns a tree holding both breaks the condition, although both
  ids came from the right minter. No L1 edit does this: each builds its
  result from one version of each container (§ Verification, property 1).
  `edit-tree` is exported for REPL use, so a user can.

The result of a broken condition is wrong chrome, not a failure:
`find-container` returns the first match, depth first, and two bars with one
key are reconciled as one.

The invariant "no container of a cell's tree lacks an id" rests on two facts:
`make-cell` and `edit-tree` are the only writers of the tree, and both stamp.

**A speculative tree is not stored.** Each store of a tree with a new group
mints an id. A feature that recomputes a tree from a base on every event, for
example a drop preview during a drag, must not store each result through
`edit-tree`. It would mint an id per event, and destroy and create a tab bar
per event (DEC-088). No such feature exists yet.

### Lookup

There is no table from id to thing (DEC-086). A thing is found in the
structure that already holds it.

```lisp
(defun find-container (tree id)
  "The container of TREE whose id is ID, or nil."
  …)
```

`find-container` is a pure depth-first walk in `src/model/tree.lisp`. This
slice uses it in tests. `window-by-id`, a search over `wm-windows`, is not
built here.

Callers use these named functions and do not search the collections
themselves. If a lookup later needs a hash table, the change is then limited
to the function and to the writers of the collection it indexes.

<!-- doctrine:section sec-02 -->
## Identity across edits

The rule is mechanical (DEC-087). Each construction site does one thing, and
no site looks at what another did.

Containers are constructed at three sites. After SL-007 and SL-008 there are
still three.

| site | what it makes | id |
|---|---|---|
| `rebuild-container` | the same container with a slot changed | keeps: it copies the id |
| `group-children` | a new group | none; the cell stamps a new one |
| `make-cell` | a default root | none; `make-cell` stamps it |

Every edit reaches one of the first two. The table lists them by what the
user does.

"Id kept" means: when the container is still in the tree after the edit has
normalised it, it has the id it had before. An edit can also remove the
container it changes. A rule change is the common case: in
`(share-h () x (tabbed () a))`, setting the inner rule to `share-v` makes
that container transparent with one child, so it collapses and the result is
`(share-h () x a)`. The rows compose: the rule change keeps the id, and the
collapse then drops the container.

| event | functions | result |
|---|---|---|
| change a rule or a param | `tree-set-rule`, `container-with-rule`, `tree-set-param` | id kept |
| change a weight; reorder children | `tree-set-weight`, `reorder-window`, `tree-swap`, `tree-promote` | id kept |
| a window enters or leaves a container | `insert-at`, `remove-window`, `enter-container`, `vacate` | each container keeps its id |
| an edit through the selection | `edit-lineage` | id kept: it rebuilds through `replant` |
| a group is made | `tree-group`, `insert-beside` → `group-children` | the group gets a new id; its parent keeps its own |
| a transparent container is left with one child | `normalise-child` | the container and its id go; what takes its place keeps its own id |
| a container is left empty | `normalise-child` | the container and its id go |
| an edit changes nothing | any | the same tree by `eq`; nothing is minted |

The last three rows need no code. `normalise-child` already returns the only
child's item in place of a collapsed container, and drops an empty one. A
no-op edit returns its input, and `stamp-ids` returns that input.

The root is never collapsed or removed (`normalise`), so no L1 edit changes
the root's id. An `edit-tree` function may still return a different tree. Its
root then has its own id, or none and is stamped with a new one.

### Identity depends on the path taken

Two edits can give the same picture and different ids. Take a transparent
container P that is not the root, and group all its children under a new
rule:

```
before            after tree-group           after normalise
P(share-h) #p     P(share-h) #p              G(tabbed) #new
├ a               └ G(tabbed) (no id)        ├ a
└ b                 ├ a                      └ b
                    └ b                      (P collapsed; #p dropped)
```

`tree-set-rule` on P gives the same tree and keeps `#p`. The design accepts
this. A command that means "the same container with a new rule" calls
`tree-set-rule`; `tree-group` always means "a new container". The rejected
alternative, letting G take P's id when P collapses, would put id logic into
`normalise` and make it depend on the stamping order.

The cost today is one tab-bar surface destroyed and one created. The case is
evidence for IDE-010, which asks whether automatic collapse should stay.

### What an edit may assume

An edit function runs before `stamp-ids`. A group it has just made has no id,
so an edit must not read the id of a container it made in the same call. No
edit reads an id at all in this slice.

<!-- doctrine:section sec-03 -->
## Windows

A window gets its id when river announces it, and keeps it for its whole life
(DEC-092). Identity belongs to the window, not to its place in a cell: a
window exists in `wm-windows` before `adopt-window` puts it in a tree, and
under SL-010 it may sit in several cells.

**Current.** The river handler makes the window and appends it to
`wm-windows` inline (`src/river/river.lisp:34`).

**Target.** One WM function does both, in `src/wm/wm.lisp`. The river handler
calls it.

```lisp
(defstruct (window (:constructor make-window (proxy node &optional id)))
  "A river window and what orrery knows about it."
  (id nil :read-only t)          ; minted when river announces it; names it outside
  proxy node …)

(defun announce-window (wm proxy node)
  "Make the window river announced as PROXY, with NODE and an id from WM's
minter, and add it last to WM's windows; return it."
  (let ((window (make-window proxy node (funcall (wm-minter wm)))))
    (setf (wm-windows wm) (append (wm-windows wm) (list window)))
    window))
```

- `make-window` keeps its two required arguments, so the tests that call
  `(make-window nil nil)` do not change. Such a window has no id; no test of
  this kind reads one.
- `announce-window` is the one function that adds to `wm-windows`.
  `reap-closed-windows` stays the one that removes. A later index over
  windows has those two writers to follow (DEC-086).
- `adopt-window` does not change. Its docstring already says it leaves the
  window struct alone.
- `window-id` is a minted name. `window-app-id` is a name the client chose.
  The docstrings say so, because the two are easy to confuse.

Nothing in production reads `window-id` in this slice. Its readers are the
tests, the default struct printer and, later, the feed, the control interface
and SL-010's membership key.

<!-- doctrine:section sec-04 -->
## Chrome

The tab bar is the one consumer of a container id inside the process
(DEC-088). Two things change: the bar's key, and how screen chrome is raised.

### The key

**Current (after SL-007).** `bar-item` builds its key with `(bar-key n)`,
where *n* is the bar's ordinal in plan order (DEC-042). The live bars form a
pool: an edit that keeps the bar count reuses every surface.

**Target.** The key is the container's id.

```lisp
(defun bar-key (id)
  "The chrome key of the tab bar of the container with ID. An error for nil:
a bar belongs to a container of a stamped tree."
  (check-type id (not null))
  (list :bar id))
```

`bar-item` loses its ordinal argument and reads the id from the bar's entry:
`(bar-key (container-id (container-entry-container (placed-bar-entry bar))))`.
The container entry gains no field (DEC-035). `tab-bars` no longer counts.
`chrome-key-ordinal` is deleted.

The live chrome table is an `equal` hash table (`wm-chrome`), so a key that
holds a string id needs no change there. `chrome-operations` reconciles by
key as before.

**`desired-chrome` needs a stamped tree.** Two visible tabbed containers
without ids would both give `(:bar nil)`, and reconciliation would treat them
as one bar. `bar-key` therefore refuses nil. In production a plan is always
evaluated from a cell's tree, which is stamped. Test fixtures that evaluate a
plan from a tree literal must stamp it (§ Verification).

The selection outline keeps its key, `(:selection edge)`. There is one
outline and it follows the selection, so it claims no container identity
(SL-008 design; DEC-077).

### Surface lifetime

A bar's surface lives while its bar is drawn. A bar is drawn for a container
entry that is visible, has a reserve with area, and whose bar has area
(`bar-box`). The set of bar keys is therefore the ids of the containers with
a drawn bar, and it changes when any of these does:

- a cell stores a tree with a container gained or lost;
- the active child of an overlay or tabbed container changes, usually by a
  focus change, so that a tabbed container inside it is hidden or shown;
- the area changes so that a bar loses or gains area;
- the shown cell changes.

| event | ordinal key (today) | id key |
|---|---|---|
| a bar appears early in plan order | every later bar moves or redraws | later bars are untouched |
| an edit keeps the bar count but changes which containers have bars | every surface is reused | one destroy and one create for each container that changed |
| focus moves between two tabbed containers inside one overlay or tabbed parent | the surface is reused | the hidden one's surface is destroyed and the shown one's created |
| a bar loses its area and later regains it | destroyed, then created | the same |
| a switch between two contexts (SL-010) | surfaces are reused | one context's bars are destroyed and the other's created |

A bar that stays drawn keeps its surface whatever else changes. A bar that
is hidden and shown again gets a new surface; the applier keeps no hidden
surfaces.

**The bound.** Each change of state that hides or shows a bar costs one
destroy or one create for that bar. A render whose chrome is unchanged costs
nothing: reconciling two equal chrome lists gives no operation
(`nothing-changed-gives-no-operations`, `t/chrome.lisp`). The design does not
bound how often the state changes. Focus that alternates between two tabbed
containers inside one overlay destroys one surface and creates one on every
change, at the rate of the focus changes.

The user accepted this bound (2026-12-05) in place of the earlier condition
"never on every frame", which the mechanism does not guarantee. The
alternative, an applier that keeps the surface of a hidden bar, was rejected:
it adds applier state and a second lifetime rule.

Geometry that keeps a bar's area never changes a key, so an animated move,
resize or transition causes moves and redraws only; an animation that takes a
bar's area to zero destroys the surface once, at that point. § Ids and the
minter states the one rule that keeps tree edits from recurring per event: a
speculative tree is not stored.

### The raise

**Current (after SL-008).** `raise-screen-chrome` walks the live table, keeps
the bars, sorts them by ordinal, raises them, and then raises the outline
strips.

**Target.** The desired list already has the order: ring strips, then tab
bars in plan order, then the outline (`desired-chrome`). The raise follows
it.

```lisp
(defun raise-screen-chrome (wm desired)
  "Place the live surface of each item of DESIRED, the desired chrome, that
has a :screen origin on top, in order: tab bars, then the selection outline,
above every window. An item with no live surface is skipped."
  (dolist (item desired)
    (when (eq :screen (first (chrome-item-origin item)))
      (let ((chrome-surface (gethash (chrome-item-key item) (wm-chrome wm))))
        (when chrome-surface
          (river-node-v1-place-top (chrome-surface-node chrome-surface)))))))
```

- Only an item with a `:screen` origin has a node to raise. A ring strip has
  a `:window` origin: it is a decoration on its window and is not raised.
  This is the same test `give-chrome-role` uses after SL-008.
- An item has no live surface when its create failed. `apply-chrome` has
  already warned.
- The raise has no sort and reads no key.

`render` computes the desired chrome once and uses it twice:

```lisp
(let ((desired (wm-desired-chrome wm)))
  (apply-chrome wm (chrome-operations (live-chrome-items wm) desired))
  (raise-screen-chrome wm desired))
```

After `apply-chrome`, every live screen surface is in the desired list, apart
from failures, so no live surface is left out of the raise.

<!-- doctrine:section sec-05 -->
## Verification

Decisions are tested as pure functions. One headless test covers what only a
running session can show. No test reads a default: every WM and cell under
test gets its minter from the test.

### Helpers (DEC-089)

| helper | where | what |
|---|---|---|
| `counting-minter ()` | `t/fixtures/` | a minter that returns 1, 2, 3, … |
| `stamped (form &optional mint)` | `t/tree-literal.lisp` | `(stamp-ids (tree-of form) mint)`, with a new counting minter by default |
| `id-form (tree)` | `t/tree-literal.lisp` | the tree's id skeleton: a container is `(id child…)`, a window is itself |
| `is-ids (expected tree)` | `t/tree-literal.lisp` | `(is (equal expected (id-form tree)))` |

`tree-form` does not change and never shows an id, so the existing tree
comparisons hold. `tree-of` builds containers without ids, as L1 does.

```lisp
(let* ((mint (counting-minter))
       (tree (stamp-ids (tree-of '(share-h () a b c)) mint)))
  (is-ids '(1 a (2 b c))
          (stamp-ids (tree-group tree 'b '(b c) 'tabbed) mint)))
```

Fixtures and callers that change:

- `make-test-wm` makes one counting minter and gives it to both the WM and
  the cell it builds.
- Each direct `make-cell` call in the tests (15 today, all in `t/cell.lisp`)
  passes `:minter (counting-minter)`.
- `evaluated-plan` evaluates a `stamped` tree. Plans in tests then have ids,
  as plans in production do.
- `plan-from-literal` gives the container of its *n*-th container entry the
  id *n*.
- A test that calls `evaluate` on a `tree-of` result and passes the plan to
  `desired-chrome` or `tab-bars` evaluates a `stamped` tree instead. Today
  these are the chrome properties in `t/properties.lisp`. The property that
  compares live and desired chrome from two plans uses one minter for both
  trees, so two different trees never share an id by position, and stamps
  each form once, so two views of the same tree have the same ids.
- The two tests named for ordinals are rewritten for ids:
  `no-bar-for-a-hidden-container-and-ordinals-skip-it` and
  `bar-ordinals-follow-the-container-entries` (`t/chrome.lisp`,
  `t/properties.lisp`).

A test that evaluates a plan and never asks for its chrome does not change.

### Tests

| group | cases |
|---|---|
| `stamp-ids` | fills every empty id, a container before the containers inside it; keeps an id already present; returns its input by `eq` when no id is empty; shares each unchanged subtree by `eq` |
| identity table | one row for each event of § Identity across edits, as `is-ids` before and after: kept on rule, param, weight, reorder, insert and remove; a group gets the next id and its parent keeps its own; a collapsed container's id is gone and its replacement keeps its own; an emptied container's id is gone; a no-op mints nothing |
| rule change, both outcomes | the container survives and keeps its id; the container becomes a transparent singleton, collapses, and its id is gone (`(share-h () x (tabbed () a))`, inner rule to `share-v`). Each outcome through `tree-set-rule` and through the selection route (`edit-lineage` with `container-with-rule`) |
| contract | an `edit-tree` function that returns a different root: the cell's root has that root's id, or a new one when it had none |
| path dependence | grouping all children of a transparent non-root container gives a new id; `tree-set-rule` on it keeps the id |
| `rebuild-container` | returns its argument when no slot differs |
| `find-container` | finds the root and a nested container; nil for an unknown id |
| minter | successive ids differ; with a generator that repeats a value, the minter skips the repeat; **collision across kinds:** an id issued to a window that has since closed is not issued again to a container |
| `random-id-generator` | two generators give different first ids (the seed is not the image default) |
| cell | `make-cell` without a minter is an error; a new cell's root has an id; after `edit-tree` no container lacks an id; an edit that changes nothing leaves the tree `eq` |
| WM | the default cell uses the WM's minter: a window id and a container id from one WM never collide; `announce-window` gives each window a distinct id and adds it last |
| chrome key | a bar's key is `(:bar id)` of its container; `bar-key` signals on nil; bar keys are the ids of the containers with a drawn bar, in container-entry order; an edit that keeps a tabbed container keeps its bar's key; grouping makes one new key and changes no other |
| chrome operations | when a bar appears earlier in plan order, the later bars get no operation; when focus moves between two tabbed children of an overlay, the operations are one destroy and one create; a plan evaluated at zero width has no bar item |
| raise | with rings, two bars and an outline desired, the raise places the bars in plan order and then the outline strips, and no ring; the bars' ids sort in the opposite order to plan order, so a raise that sorts by key fails; an item with no live surface is skipped |

The minter tests use the real `make-minter` with a scripted generator. A
counting minter cannot show a fault in collision handling.

### Properties

Over random sequences of edits on a stamped tree, with a counting minter:

1. No id occurs twice in a tree.
2. No container of a stamped tree lacks an id.
3. The ids an edit mints equal the containers without an id in the edit's
   result, counted before stamping. This is zero for a no-op and for any edit
   that makes no group, and one for a group that survives `normalise`.
4. After a rule, param, weight or reorder edit on the container that holds a
   window, one of two things is true: the window's holder has the id it had
   before, or that id is no longer in the tree (the container collapsed).
   The id is never on a different container.
5. An id that has left the tree does not come back.

Property 3 uses an independent count (a walk for empty ids), not `stamp-ids`
itself.

### Headless

One case in `t/chrome-headless.lisp`. Two tabbed containers are on screen.
A third is then made earlier in plan order than both. The test reads each
container's id from the cell's tree and asserts, through the live chrome
table, that each of the two earlier ids still maps to the surface object it
had before, and that the new id maps to a surface that did not exist before.

A renderer that keys bars by ordinal fails this: the new bar takes ordinal 0,
so the first two surfaces would pass to other containers.

### Policy

POL-001: the three systems compile with zero warnings. The new exports are
added to the export tests in `t/layers.lisp` where those pin the list.

<!-- doctrine:section sec-06 -->
## Code impact

Paths are as they will stand after SL-007 and SL-008.

| path | layer | change |
|---|---|---|
| `src/model/ids.lisp` | L1 | new in main: `+id-alphabet+`, `nanoid` (from the `nanoid` workspace); `make-minter`, `random-id-generator`. `mint-id` is not brought in |
| `src/model/tree.lisp` | L1 | `container`: `id` slot, `:id` constructor key, no copier; `rebuild-container`: `:id` key, returns its argument when nothing differs; new `stamp-ids`, `find-container` |
| `src/model/chrome.lisp` | L1 | `bar-key (id)` refuses nil; `bar-item` and `tab-bars` lose the ordinal; `chrome-key-ordinal` deleted; `chrome-item` docstring |
| `src/wm/cell.lisp` | L2 | `cell`: `minter` slot, required at `make-cell`; `make-cell` and `edit-tree` stamp; header comment |
| `src/wm/wm.lisp` | L2 | `wm`: `minter` slot and initarg; the default cell is built in `initialize-instance`; `window`: `id` slot; new `announce-window`; `render` passes the desired chrome to the raise |
| `src/wm/chrome.lisp` | L2 | `raise-screen-chrome (wm desired)` |
| `src/river/river.lisp` | L3 | the window handler calls `announce-window` |
| `src/packages.lisp` | — | exports: `container-id`, `stamp-ids`, `find-container`, `make-minter`, `nanoid`, `window-id`, `wm-minter`, `announce-window`; `chrome-key-ordinal` removed |
| `orrery.asd` | — | `ids.lisp` joins the model components of `orrery`, before `tree`; `ids` joins the unit files of `orrery/tests` |
| `t/fixtures/`, `t/tree-literal.lisp` | tests | `counting-minter`, `id-form`, `is-ids`; `make-test-wm`, `evaluated-plan`, `plan-from-literal` as in § Verification |
| `t/tree.lisp`, `t/properties.lisp`, `t/cell.lisp`, `t/chrome.lisp`, `t/chrome-applier.lisp`, `t/chrome-headless.lisp`, new `t/ids.lisp` | tests | the cases of § Verification; literal `(:bar n)` keys become `(:bar id)`; every direct `make-cell` call passes a minter; chrome properties evaluate stamped trees |

The four callers of `edit-tree` and every L1 edit function keep their
signatures.

### Reloading a running image

`container`, `window` and `cell` each gain a slot. A struct cannot be
redefined with a new slot in a running image: the old instances do not fit
the new definition. The facade docstring gains one more "start a fresh Lisp
image once more after SL-009 lands" line, in the same form as the earlier
ones.

### Governance to revise at reconcile

| record | change |
|---|---|
| ADR-004 §1 | the container shape gains the id |
| ADR-004 §6 | "not an identity across plans" holds for the entry; the container's id is an identity |
| SPEC-002 | the container shape; the tree-edit table gains keep, mint and drop; the minter and stamping; the line that says a separate identity is needed |
| DEC-042 | superseded in part by DEC-088: the key is the id; "nothing else changes" is wrong (the raise; the pool is gone) |
| DEC-064 | note: its alternative B (a stable container id) is now available |
| IMP-029 | fulfilled; its alphabet note already says 32 symbols |

### Decisions and open questions

This design applies DEC-084 (stamping; the cell holds its minter), DEC-085
(one minter, a set that only grows), DEC-086 (derived lookup), DEC-087
(mechanical identity), DEC-088 (the bar key and the raise), DEC-089 (tests),
DEC-090 (opaque ids, no printer) and DEC-092 (window ids at announcement).

No question is open. Follow-ups, none of them in this slice: the selection
named by id; `window-by-id`; a minter operation for ids read from outside the
session; IDE-009 and IDE-010.

