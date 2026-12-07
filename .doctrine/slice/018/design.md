<!-- doctrine:section sec-overview -->
## Overview

### What changes

Today the keys that send something to the next or previous context
(`move-to-{next,previous}-context`, `carry-to-{next,previous}-context`) send
the focused window, even when a container is outlined. After this slice they
send the outlined container when there is one: every window in it leaves the
current context and joins the adjacent one, and the container arrives there
as one child with its rule, params, inner weights and id. Windows the
adjacent context already holds stay where they are there (DEC-210).

```
current context                      adjacent context
share-h                              share-h
├─ a                                 ├─ y
└─ share-v  ◄ outlined               └─ share-v      ← arrives as one child
   ├─ b                                 ├─ b
   └─ c                                 └─ c
        │ move-to-next-context
        ▼
share-h
└─ a
```

Nothing else changes. `move-window` (the REPL and control-socket function)
still takes a window (DEC-212). The attach keys still attach the focused
window, with or without an outline (DEC-215).

### Terms

- **Item**: a window or a container (DEC-158).
- **Outlined container**: the container a seat's selection stands for, level
  1 or above (`outlined-container`).
- **Selected item**: the outlined container, else the focused window
  (`selected-item`).
- **Cell**: a context's tree, floating list, plan and hint.
- **Occurrence**: one (cell, window) entry in a seat's focus history.
- **Commanding seat**: the seat whose key ran the command.
- **Overlap**: the windows of the moved container that the destination cell
  already holds, as tiles or floats.

### Where the work sits

The layers are ADR-003's: pure decisions in the model, a thin applier in the
WM, and the commands on top.

| layer | file | what it gains |
|---|---|---|
| model | `src/model/tree.lisp` | `remove-window` renamed `remove-item`; no new edit |
| model | `src/model/focus-history.lisp` | `recent-first`, the arrival order |
| model | `src/model/selection.lisp` | `arrived-selection`, the outline after carry |
| WM | `src/wm/cell.lisp` | `edited-tree`, `store-edited-trees`, `expect-departure` |
| WM | `src/wm/context.lisp` | `forget-cell-windows`, `move-container-to-context` |
| commands | `src/commands/commands.lisp` | `item-to-adjacent`, `move-item`, `carry-item`, `outline-arrived` |

The tree already accepts a container wherever it accepts a window:
`tree-insert` places any item, and removing every window of a container
removes the container (`normalise`). So neither the cut nor the graft needs
a new tree edit.

### Boundaries

- Only the four adjacent-context move and carry commands change behaviour.
- A container holds tiles only (`add-floating` refuses a container), so no
  floating occurrence moves. A window of the container may float in the
  destination already: that is overlap.
- The source is always the current context, because only the adjacent
  commands reach the new path.
- The root is never moved: with the root outlined the commands do nothing
  (DEC-158).

### Sequencing

SL-017 (restore across a restart) is being implemented and edits
`src/model/tree.lisp` and `src/packages.lisp`. This design needs nothing from
it. Its restore requires that no container id appears twice; a moved
container leaves its source, so that holds. Plan this slice on the tree as it
stands after SL-017 lands, and re-read the functions named here at that
point.

<!-- doctrine:section sec-model -->
## Model: the pure parts

Three small changes, all in `src/model/`, all pure.

### `remove-item`, and `tree-insert` for any item

`remove-window` already removes any item: its body finds the item's lineage
and drops its child. It is renamed `remove-item`, with its parameter and
docstring. Behaviour is unchanged. `tree-remove-windows` and `tree-group`
call it under the new name.

`tree-insert`'s parameter `window` becomes `item`, and its docstring says
that the item is a window or a container. Its `check-type` and body already
allow both.

### The graft is `tree-insert`

No new function. `tree-insert` places the container at a tree position and
returns the tree normalised (`edit-container` ends in `normalise`). The
arriving container may have lost windows to overlap, so `normalise` decides
what stands in the destination:

| arriving container | what stands in the destination |
|---|---|
| two or more children, or a rule that is not transparent | the container, as one child at weight 1 |
| one child, a window, and a transparent rule | that window alone, at weight 1, keeping its marks |
| one child, a container, and a transparent rule | what that inner container arrives as, by these same rows, at weight 1; the outer container and its id are gone |

The container's own child carries no marks (`reitem`). Marks of the windows
inside travel on their children. Weights inside the container travel; the
outer weight is 1, as for any inserted item (DEC-211).

### Stripping overlap

No new function. The container is itself a tree, so
`(tree-remove-windows container overlap)` gives the container without those
windows, normalised with the container as root. The root is never collapsed
there; the insert collapses it afterwards, as the table says.
`replace-children` keeps the container's id, rule and params.

### `recent-first`

The arrival order of DEC-216, as a function of two lists:

```lisp
(defun recent-first (windows history)
  "WINDOWS ordered by HISTORY, a list of windows, most recent first: those
HISTORY holds, in its order, then the rest in their own order."
  (append (remove-if-not (lambda (window) (member window windows :test #'eq))
                         history)
          (remove-if (lambda (window) (member window history :test #'eq))
                     windows)))
```

`windows` is the arriving windows in tree order; `history` is the commanding
seat's focus history in the source cell. It lives in
`src/model/focus-history.lisp`.

### `arrived-selection`

After a carry, the seat's selection must stand for whatever the container
arrived as (DEC-214). The table above shows that this is not always the
container that left, so the arrived item is found by what it holds, not by
its id:

```lisp
(defun arrived-selection (windows tree window history)
  "The selection that stands for the item WINDOWS arrived in TREE as, through
WINDOW, under HISTORY: the outermost container below the root, on WINDOW's
lineage, whose windows are all among WINDOWS. Nil when there is none."
  (let ((item (find-if (lambda (item)
                         (and (container-p item)
                              (subsetp (tree-windows item) windows)))
                       (reverse (butlast (lineage tree window))))))
    (and item (selection-of item tree window history))))
```

It lives in `src/model/selection.lisp`. Why this finds the arrived item:
the arriving windows enter as one child, and `tree-insert` always places
that child in the root or next to an existing item. So every container above
it, below the root, holds a window that did not arrive. The root is never a
candidate: `butlast` drops it from the lineage.

It gives nil, so no outline, in the two cases DEC-214 names: the windows
arrived as one window (no container qualifies), and `window` did not arrive
because the destination already held it (every container on its lineage
holds it, and it is not among `windows`).

### Invariants

- A cell's tree holds a window at most once (ADR-005). Only windows the
  destination does not hold are inserted, so this is kept.
- No container id appears twice in a WM once the command returns (DEC-085).
  The container and the containers inside it leave the source tree in the
  same command, and `stamp-ids` keeps the ids they carry.

### Tests this section owes

In `t/tree.lisp`, as tree literals (STD-002):

- inserting a container at `:last` adds it as one child, structure and inner
  weights kept, outer weight 1
- inserting at `(:after w)` puts it after `w` in `w`'s container
- inserting at `(:beside w side)` where the handler gives no position groups
  it with `w`
- a transparent container with one window arrives as that window, with its
  marks
- a transparent container whose one child is a container arrives as the
  inner container
- a one-child container whose rule is not transparent arrives as a container
- removing every window of a nested container from a tree removes the
  container

In `t/focus-history.lisp`:

- `recent-first` puts focused windows first in history order, then the rest
  in the given order; with an empty history, the given order

In `t/selection.lisp`:

- `arrived-selection` stands for the container the windows arrived as, when
  it is placed in the root, after an anchor inside a nested container, and
  grouped beside a target
- in a tree that held nothing else, it stands for the container
- nil when the windows arrived as one window
- nil when the window is not among the arrived windows

<!-- doctrine:section sec-move -->
## The move between cells

### The rule: every state between the steps is valid

A command can unwind part-way, and the manage sequence publishes whatever it
leaves. So the move is ordered so that stopping after any step leaves a
state the rest of orrery accepts:

- no container id in two trees (DEC-085; the restart codec of SL-017 rejects
  such a snapshot, and the saver would keep its last good file)
- no window of the container in neither tree
- no history entry for a window its cell does not hold (DEC-095)

There is no rollback. Everything that can fail by computing is done first
and writes nothing to a tree. The two trees are then stored by two slot
writes with nothing between them.

### In `src/wm/cell.lisp`

`edit-tree` computes and stores in one step. The move needs the two apart:

```lisp
(defun edited-tree (cell function)
  "The tree EDIT-TREE would store: FUNCTION of CELL's tree, stamped with
CELL's minter. Stores nothing."
  (stamp-ids (funcall function (cell-%tree cell)) (cell-%minter cell)))

(defun edit-tree (cell function)
  (setf (cell-%tree cell) (edited-tree cell function)))

(defun store-edited-trees (cell tree other-cell other-tree)
  "Store TREE in CELL and OTHER-TREE in OTHER-CELL, each the tree EDITED-TREE
returned for its cell. Two slot writes and nothing else: no call that can
signal comes between them."
  (setf (cell-%tree cell) tree
        (cell-%tree other-cell) other-tree))
```

The file's header rule becomes: `edit-tree` and `store-edited-trees` are the
only writers of the tree, and both store only stamped trees.

`cell-remove-windows` drops the stale plan and clears the hint before it
stores. That part gets a name, so the move can run it as its own step:

```lisp
(defun expect-departure (cell windows)
  "Drop CELL's stale plan and clear its hint when the hint's target is among
WINDOWS, which are about to leave its tiles."
  ...)
```

`cell-remove-windows` calls it and is otherwise unchanged.

### In `src/wm/context.lisp`

`detach-from-context` forgets every seat's occurrences of one window in one
cell. The move needs the same for a list, so the predicate gets a function
that both use:

```lisp
(defun forget-cell-windows (wm cell windows)
  "Drop every seat's occurrences of WINDOWS in CELL (see FORGET-OCCURRENCES):
one pass, so a seat's focus falls to a window that stays."
  ...)
```

`detach-from-context` is otherwise unchanged.

```lisp
(defun move-container-to-context (wm seat container destination source)
  "Move CONTAINER, a container of SOURCE's tree other than its root, and every
window in it to DESTINATION. Returns the windows that arrived there."
  ...)
```

`seat` is the commanding seat. It is the only seat whose history gains
destination occurrences (DEC-216, which narrows DEC-213's "each seat").

**Checks.** Every check runs before anything is written.

1. `destination` and `source` are contexts of `wm`.
2. Nothing, returning nil, when `destination` is `source`, or when
   `container` is the root of the source tree or is not in it (no parent on
   its lineage).
3. Refuse, changing nothing, when a window of the container is not
   attachable (`check-attachable`), as `move-to-context` refuses one.

**Prepare.** Nothing here writes a tree or a history.

4. Read:
   - `windows`: `(tree-windows container)`
   - `overlap`: those the destination cell holds (`cell-holds-window-p`)
   - `arriving`: the rest, in tree order
   - `ordered`: `(recent-first arriving (seat-focus-history seat source-cell))`
5. Compute the two trees with `edited-tree`:
   - the source's: `(tree-remove-windows tree windows)`
   - the destination's, when `arriving` is not empty:
     `(tree-insert tree (tree-remove-windows container overlap) position)`,
     where `position` is `(entry-position destination destination-cell seat)`;
     otherwise the tree it holds. `entry-position` takes the destination's
     hint (DEC-211); that is the one write in this part.

**Apply.** Each step leaves a valid state.

6. `(forget-cell-windows wm source-cell windows)`.
7. `(expect-departure source-cell windows)`.
8. `(store-edited-trees destination-cell destination-tree source-cell
   source-tree)`.
9. When there is a seat, `remember-window` each of `ordered`, in order, in
   the destination cell (DEC-213, DEC-216).
10. `tidy-contexts`, then return `arriving`.

```mermaid
sequenceDiagram
  participant C as command
  participant M as move-container-to-context
  participant D as destination cell
  participant H as seat histories
  participant S as source cell
  C->>M: container, destination, source
  M->>S: read windows, focus history
  M->>D: read which windows it holds
  M->>D: entry-position (takes the hint)
  Note over M: compute both stamped trees, store neither
  M->>H: forget the source occurrences (every seat)
  M->>S: drop the plan, clear the hint
  M->>D: store tree
  M->>S: store tree
  M->>H: remember arrivals (commanding seat), most recent first
  M-->>C: arriving windows
```

### What an unwind leaves

| unwind during | state left |
|---|---|
| checks, or prepare | nothing changed, except that the destination's hint may have been taken and an id may have been minted and not used |
| step 6 or 7 | the move has not happened; seats have lost focus history for the container's windows in the source, and the source's plan and hint may be gone. The next manage sequence plans the cell again |
| step 9 | the move has happened; some arrivals have no history entry for the commanding seat, as for a window no seat has focused |
| step 10 | the move has happened; the context sequence is not tidied until the next command that tidies it |

Step 8 is two slot writes; nothing in it can signal. Only the WM thread
touches this state (ADR-002), so nothing else runs between them.

The windows are never orphaned, so the no-context warning of
`detach-from-context` has no counterpart here.

### Why this is not `move-to-context` generalised

A window occurrence can float, and a tiled window's marks sit on the child
that `tree-insert` builds anew, so `move-to-context` has a floating branch
and re-applies marks. A container holds tiles only and its windows' marks
travel inside it. The window path also runs as attach, then detach, each
complete in itself, which is valid for a window (it may be in two contexts)
and not for a container. The two paths share the arrival rule
(`entry-position`) and the forgetting of occurrences (`forget-cell-windows`).

### What each rule gives

| case | result | rule |
|---|---|---|
| no overlap | the container arrives whole | — |
| some overlap | overlapping windows keep their place, marks, layer and history entry in the destination; the rest arrive with the structure; all leave the source | DEC-210, DEC-213 |
| all overlap | nothing is inserted and the hint is not taken; the windows leave the source | DEC-210 |
| destination has a `:beside` hint on its anchor | the container is placed by the hint, and the hint is taken | DEC-211 |
| destination is the trailing context | the tidy in step 10 appends a new trailing context | DEC-099 |
| source emptied, user stays | the source is current, so it remains | DEC-099 |
| source emptied, user follows (carry) | the switch that follows tidies it away when it is unnamed | DEC-099 |
| another seat focused a moved window | its source occurrences are forgotten; it gets none in the destination | DEC-216 |
| the source's hint targeted a moved window | cleared by `expect-departure` | DEC-025 |

### Boundary conditions

- **No seat.** `entry-position` already works without one (no anchor, so
  the policy alone decides); the history writes are skipped.
- **Destination is current.** Not reachable from the commands. The windows
  are still appended to the back of the commanding seat's history. Its focus
  there is left alone when it has one; when it has none, the first arrival
  becomes its focus, as for an attach (RV-084 F-2).
- **Marks.** A mark belongs to an occurrence (DEC-153). Arriving windows keep
  theirs because their children travel. Overlapping windows keep the
  destination's and lose the source's.

### Cell docstring

`src/wm/cell.lisp` says each id "came from this cell's minter". Every cell of
a WM shares one minter (DEC-085), and an arriving container carries an id the
destination cell did not mint itself. The wording becomes "the WM's minter".

### Tests this section owes

In `t/context.lisp`, on WMs built by `make-test-wm` with a structured source
tree (its `:tree` and `:contexts` keys already take tree literals). Each test
that depends on where the container lands sets the destination context's
new-window policy itself; none reads `*new-window-policy*` (STD-001).

- the container arrives in the destination as one child and the source keeps
  only what was outside it
- the container has the same id in the destination, and no id is in both
  trees afterwards
- a window the destination already tiles stays in place with its own marks
  and its place in the seat's history; the rest arrive; all leave the source
- a window the destination floats stays floating
- when the destination holds every window, its tree and hint are unchanged
  and the source loses the windows
- the destination's hint places the container and is taken
- arriving windows carry their source marks
- the commanding seat's history gains the arriving windows at the back, in
  its source order, then never-focused windows in tree order
- a second seat gains no destination occurrence, and its focus in the source
  falls to a window that stayed
- the source's hint on a moved window is cleared
- moving into the trailing context adds a new trailing context
- a container holding a window that is not attachable is refused and nothing
  changes
- the root, a container of another tree, and `destination` = `source` change
  nothing
- an early fault: the WM's minter signals while the destination tree is
  prepared (a `:beside` hint whose grouping needs a new id). Both trees and
  every seat's history are as before
- a late fault: the minter signals in the final tidy (the destination is the
  trailing context, so the tidy adds a context). The container is in the
  destination with its structure, the source has lost it, the commanding
  seat's history in the destination is exactly the arrival order (so the
  arrivals were recorded before the tidy), every history entry names a
  window its cell holds, no id is in two trees, and the restart codec
  encodes and decodes the state
- both faults come from a minter the test passes to `make-test-wm`; no hook
  is added to shipped code. Steps 6 and 7 have no such seam: that an unwind
  there leaves a valid state rests on the table above, not on a test
- `detach-from-context` and `cell-remove-windows` behave as before (existing
  tests stay green)

<!-- doctrine:section sec-commands -->
## Commands and the kept outline

All in `src/commands/commands.lisp`.

### Subject

```lisp
(defun item-to-adjacent (direction function)
  "Call FUNCTION with the current seat's selected item, then the adjacent
context DIRECTION of the current one, if there is an item other than the root
and a context."
  ...)
```

The item is `selected-item` for the current seat in the current cell: the
outlined container, else the focused window. It is read as the other
selection commands read it (`change-selection`): the seat's selection, the
cell's tree, `seat-focus` and the seat's stored history. The cases follow
from existing rules, with no new ones (DEC-212):

| state | item |
|---|---|
| a container outlined | that container |
| the root outlined | the root: nothing is called |
| no outline, or a void selection | the focused window |
| a float focused | the float (no container is outlined without a focus in the tree) |
| a switch is previewing another window | the previewed window: the selection does not apply to it |
| a switch is previewing the selection's own window | the outlined container, or nothing for the root: the outline is drawn in that state, and the command acts on what is drawn |
| no focus | none: nothing is called |

The two preview rows are one rule. The outline is drawn from this same
resolver with these same arguments (`desired-chrome` in `src/wm/wm.lisp`),
and stepping a preview back to the window the selection was made on leaves
the stored history and the tree unchanged, so the selection applies again.
No pending-switch case is added to the resolver: the in-context verbs of
DEC-158 behave the same way.

The root is excluded here, not in `carry-item`, so that a carry with the
root outlined neither moves nor switches.

`window-to-adjacent` stays, used by the two attach commands only (DEC-215).

### Move and carry

`carry-window` is replaced by `carry-item`; there is one carry path for a
window and a container.

```lisp
(defun move-item (item context)
  "Move ITEM from the current context to CONTEXT: a container by
MOVE-CONTAINER-TO-CONTEXT, returning the windows that arrived; a window by
MOVE-WINDOW."
  (if (container-p item)
      (move-container-to-context *wm* (current-seat) item context
                                 (current-context))
      (move-window item context)))

(defun carry-item (item context)
  "Move ITEM to CONTEXT, follow it there with the focus on the window that
was focused, and keep a moved container outlined (DEC-214)."
  (let* ((focus (focused-window))
         (source-cell (current-cell))
         (arrived (move-item item context)))
    (unless (cell-holds-window-p source-cell focus)
      (focus-in-context focus context)
      (when (container-p item)
        (outline-arrived arrived focus context)))))
```

`focused-window` is read before the move. For a window item it is the item,
so the window path is what `carry-window` does today. For a container it is a
window inside the container, by construction of the outline. A window the
destination already held is focused where it is (DEC-213).

The user follows only when the focused window has left the source cell.
Every move that happens takes it out of the source, overlap included; a
refused move (a window that is not attachable) leaves it there, and then
carry neither switches nor focuses. `carry-window` has no such guard today;
`carry-item` adds it for both kinds of item.

| command | calls |
|---|---|
| `move-to-next-context`, `move-to-previous-context` | `(item-to-adjacent direction #'move-item)` |
| `carry-to-next-context`, `carry-to-previous-context` | `(item-to-adjacent direction #'carry-item)` |
| `attach-to-next-context`, `attach-to-previous-context` | unchanged |

The four docstrings say "the selected item: the outlined container, else the
focused window". The README's description of these keys is updated to match.

### The outline after carry

```lisp
(defun outline-arrived (windows window context)
  "Make the current seat's selection stand for the item WINDOWS arrived in
CONTEXT's tree as, through WINDOW (see ARRIVED-SELECTION). Nothing without a
seat."
  ...)
```

It sets the seat's selection to
`(arrived-selection windows tree window (seat-stored-history seat))`, where
`tree` is the tree the destination cell holds.

It runs after `focus-in-context`, because that replaces the seat's stored
history and a selection applies only under the history it was made with
(DEC-069).

What is outlined, by case:

| what arrived | outline |
|---|---|
| the container | the container |
| an inner container, every container above it having collapsed | the inner container: it is the unit that moved |
| one window | none (DEC-214) |
| anything, when the focused window was overlap | none (DEC-214) |

A second carry acts on the same unit, because it is still outlined.

After a move that stays, nothing is written and no outline results
(DEC-214). No code clears it: the source tree is a new object, so the old
selection no longer applies (DEC-069).

### Tests this section owes

In `t/context.lisp`, running the commands on a hand-built WM. No test relies
on the default keymap or on default variable values (STD-001).

- with a container outlined, `move-to-next-context` moves the container; the
  user stays; the seat has no outline
- with a container outlined, `carry-to-next-context` moves it, switches, and
  focuses the window that was focused
- after carry the same container is outlined in the destination, and a second
  carry moves it again
- after carry of a container that collapsed to an inner container, the inner
  container is outlined
- after carry of a container that collapsed to one window, nothing is outlined
- after carry when the focused window was overlap and other windows arrived,
  it is focused where it was and nothing is outlined
- carry when the destination already holds every window: the windows leave
  the source, the destination's tree and hint are unchanged, the user
  switches, the focused window is focused at its existing place, and nothing
  is outlined
- during a pending switch, through the command: previewing another window
  moves that window only; previewing the selection's own window moves the
  outlined container; each test asserts what left the source
- with the root outlined, move and carry change nothing and do not switch
- when the move is refused (a window that is not attachable), carry does not
  switch: for a window, for a container, and for a container whose focused
  window the destination already holds
- with a float focused, move and carry act on the float, as before
- with no outline, move and carry act on the focused window, as before
- with a container outlined, `attach-to-next-context` attaches the focused
  window only (DEC-215)

<!-- doctrine:section sec-impact -->
## Code impact and governance

### Code impact

| path | change |
|---|---|
| `src/model/tree.lisp` | `remove-window` → `remove-item`; `tree-insert` parameter and docstring |
| `src/model/selection.lisp` | new `arrived-selection` |
| `src/model/focus-history.lisp` | new `recent-first` |
| `src/wm/context.lisp` | new `forget-cell-windows`, used by `detach-from-context`; new `move-container-to-context` |
| `src/wm/cell.lisp` | new `edited-tree`, `store-edited-trees`, `expect-departure`; header rule on tree writers; docstring: "the WM's minter" |
| `src/commands/commands.lisp` | new `item-to-adjacent`, `move-item`, `carry-item`, `outline-arrived`; `carry-window` removed; four commands rewired; docstrings |
| `src/packages.lisp` | exports for the new names (`remove-window` is not exported) |
| `README.md` | the move and carry keys act on the selected item |
| `t/tree.lisp`, `t/focus-history.lisp`, `t/selection.lisp`, `t/context.lisp` | the tests each section lists |
| `t/context-headless.lisp` | one case, below |
| `t/fixtures/wm.lisp` | a helper only if the tests repeat the same structured two-context WM (STD-003) |
| `t/commands.lisp` | `select-up`, `wm-seat`, `preview-candidate` move to `t/fixtures/wm.lisp` (STD-003) |
| `t/fixtures/ids.lisp` | the fault tests' minter: `signalling-minter`, `minter-fault`, `minter-fault-call-of` |

No new shipped default and no keymap change: the existing keys gain the
behaviour. So POL-002's perturbation run needs no new row.

### Governance applied

| source | how this design meets it |
|---|---|
| ADR-003 | decisions are pure (`tree-insert`, `recent-first`, `arrived-selection`); the WM function only reads, applies and records |
| ADR-004 §4 | each cell's tree is normalised once per edit; the root is never collapsed |
| ADR-005, REQ-007 | membership stays per window; no window twice in a cell |
| DEC-085 | the container keeps its id; no id is in two trees once the command returns |
| DEC-096 | no window is ever in no context: both trees are stored together; arrivals go to the back of the history |
| DEC-095 | no history entry names a window its cell does not hold, at any step |
| ADR-002 | only the WM thread touches the state, so the paired store is not interleaved |
| DEC-153 | an existing destination occurrence keeps its marks and layer |
| DEC-158, DEC-073, DEC-069, DEC-176 | subject, kept selection, voiding, and finding the item again |
| DEC-210 to DEC-216 | this slice's decisions, each cited where it applies |
| POL-001, STD-001 to STD-003 | zero warnings; tests supply their own keymap and state behaviour; shared helpers in `t/fixtures/` |

### For reconcile (not decided here)

- REQ-014: add a criterion that the adjacent-context move and carry commands
  act on the outlined container.
- DEC-084: "this cell's minter" → the WM's minter.
- DEC-073 and DEC-158: point to DEC-214 for what keeping the selection means
  when the item leaves the cell.
- DEC-214: say that a container collapsed to an inner container leaves that
  inner container outlined.
- DEC-096 and DEC-153: note that a container move applies them window by
  window.
- SPEC-002 (draft): add the graft to its tree edits.

### Open questions and assumptions

None. The inquiry's questions are all settled (DEC-210 to DEC-216, DEC-085).

<!-- doctrine:section sec-verification -->
## Verification

### Unit tests

Each section above lists the tests it owes. They are pure or run on a
hand-built WM; none needs river.

### Headless case

One case in `t/context-headless.lisp`, the only thing the unit tests cannot
show: that river hides and shows the right windows after a container move.

- Start with three windows in the current context, two of them in a nested
  container; outline that container; run `move-to-next-context`.
- Expect: the two windows are hidden and the remaining window fills the
  output. After switching to the next context, the two windows are shown with
  the container's arrangement.

### Gates

- `just test`
- `just lint`, zero warnings (POL-001)
- `just integration`
- `just perturb` (POL-002)

Run them in a fresh `nix develop`.

### Evidence that changes

`t/tree.lisp` has one test that names `remove-window`; it follows the
rename. Existing tests of the four commands with no outline must stay green
unchanged: they pin that the window path is as before.

