<!-- doctrine:section sec-overview -->
## Overview

### What changes

Today the keys that send something to the next or previous context
(`move-to-{next,previous}-context`, `carry-to-{next,previous}-context`) send
the focused window, even when a container is outlined. After this slice they
send the outlined container when there is one: every window in it leaves the
current context and joins the adjacent one, and the container arrives there
as one child with its rule, params, inner weights and id.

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
| model | `src/model/tree.lisp` | `tree-graft`; `remove-window` renamed `remove-item` |
| model | `src/model/focus-history.lisp` | `recent-first`, the arrival order |
| WM | `src/wm/context.lisp` | `leave-cell`, `move-container-to-context` |
| commands | `src/commands/commands.lisp` | `item-to-adjacent`, `move-item`, `carry-item` |

The tree already accepts a container wherever it accepts a window:
`tree-insert` places any item, and removing every window of a container
removes the container (`normalise`). So the cut needs no new tree edit, and
the graft is `tree-insert` followed by `normalise`.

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

### `remove-item`

`remove-window` already removes any item: its body finds the item's lineage
and drops its child. It is renamed `remove-item`, with its parameter and
docstring. Behaviour is unchanged. `tree-remove-windows` and `tree-group`
call it under the new name.

`tree-insert`'s parameter `window` becomes `item`, and its docstring says
that the item is a window or a container. Its `check-type` and body already
allow both.

### `tree-graft`

```lisp
(defun tree-graft (tree item tree-position)
  "TREE with ITEM, a window or a container, inserted at TREE-POSITION as
TREE-INSERT places it, then normalised. TREE itself when ITEM is already in
it."
  (normalise (tree-insert tree item tree-position)))
```

`normalise` matters because the arriving container may have lost windows to
overlap. Two cases follow from `normalise` as it is:

| arriving container | result in the destination |
|---|---|
| two or more children, or a rule that is not transparent | the container, as one child at weight 1 |
| one child and a transparent rule | that child alone, at weight 1, keeping its marks; the container and its id are gone |

The container's own child carries no marks (`reitem`). Marks of the windows
inside travel on their children. Weights inside the container travel; the
outer weight is 1, as for any inserted item (DEC-211).

### Stripping overlap

No new function. The container is itself a tree, so
`(tree-remove-windows container overlap)` gives the container without those
windows, normalised with the container as root. The root is never collapsed
there; `tree-graft` collapses it afterwards when it has one child and a
transparent rule. `replace-children` keeps the container's id, rule and
params.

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

### Invariants

- A cell's tree holds a window at most once (ADR-005). The graft inserts only
  windows the destination does not hold, so it keeps this.
- No container id appears twice in a WM (DEC-085). The container and the
  containers inside it leave the source tree in the same operation, and
  `stamp-ids` keeps the ids they carry.

### Tests this section owes

In `t/tree.lisp`, as tree literals (STD-002):

- grafting a container at `:last` adds it as one child, structure and inner
  weights kept, outer weight 1
- grafting at `(:after w)` puts it after `w` in `w`'s container
- grafting at `(:beside w side)` where the handler gives no position groups
  it with `w`
- a transparent container with one child arrives as that child, with its
  marks
- a one-child container whose rule is not transparent arrives as a container
- removing every window of a container from a tree removes the container
  (existing behaviour, pinned for a nested container)

In `t/focus-history.lisp`:

- `recent-first` puts focused windows first in history order, then the rest
  in the given order; with an empty history, the given order

<!-- doctrine:section sec-move -->
## The move between cells

Both functions are in `src/wm/context.lisp`.

### `leave-cell`

`detach-from-context` does four things after its checks: remove the window
from the cell, forget every seat's occurrences of it there, warn when it is
now in no context, and tidy the contexts. That part is extracted, for a list
of windows:

```lisp
(defun leave-cell (wm cell windows)
  "Remove WINDOWS from CELL: their leaves and floating entries, the stale
plan, the hint when its target is among them, and every seat's occurrences of
them there, each seat's focus falling to the next window of that cell. Warn
when one of them is now in no context. Then TIDY-CONTEXTS."
  ...)
```

`detach-from-context` keeps its checks and calls `(leave-cell wm cell (list
window))`. Its behaviour is unchanged. The container move calls `leave-cell`
with every window of the container, so the source cell is edited once and
normalised once, and the emptied container disappears with its windows.

### `move-container-to-context`

```lisp
(defun move-container-to-context (wm seat container destination source)
  "Move CONTAINER, a container of SOURCE's tree other than its root, and every
window in it to DESTINATION. True when it moved."
  ...)
```

Steps, in order. Every check runs before either cell changes.

1. `destination` and `source` are contexts of `wm`.
2. Nothing, returning nil, when `destination` is `source`, or when `container`
   is the root of the source tree or is not in it (no parent on its lineage).
3. Read, before any write:
   - `windows`: `(tree-windows container)`
   - `overlap`: those the destination cell holds (`cell-holds-p`)
   - `arriving`: the rest, in tree order
   - `ordered`: `(recent-first arriving (seat-focus-history seat source-cell))`
4. When `arriving` is not empty:
   - take `(entry-position destination destination-cell seat)`, which takes
     the destination's hint (DEC-211)
   - `edit-tree` the destination with
     `(tree-graft tree (tree-remove-windows container overlap) position)`
   - when there is a seat, `remember-window` each of `ordered`, in order, in
     the destination cell (DEC-213, DEC-216)
5. `(leave-cell wm source-cell windows)`.

```mermaid
sequenceDiagram
  participant C as command
  participant M as move-container-to-context
  participant D as destination cell
  participant H as seat history
  participant S as source cell
  C->>M: container, destination, source
  M->>S: read windows, focus history
  M->>D: read which windows it holds
  M->>D: entry-position (takes the hint)
  M->>D: edit-tree: graft the stripped container
  M->>H: remember arriving windows, most recent first
  M->>S: leave-cell: remove windows, forget occurrences
  M-->>C: true
```

The destination is written before the source, as in `move-to-context`
(DEC-096): if the graft signals, the source still holds everything.

### What each rule gives

| case | result | rule |
|---|---|---|
| no overlap | the container arrives whole | — |
| some overlap | overlapping windows stay where they are in the destination, with their own marks and layer; the rest arrive with the structure; all leave the source | DEC-210 |
| all overlap | nothing is grafted, the hint is not taken; the windows leave the source | DEC-210 |
| destination has a `:beside` hint on its anchor | the container is placed by the hint, and the hint is taken | DEC-211 |
| source emptied | the source context is tidied by the sequence rules when it is not current | DEC-099 |
| another seat focused a moved window | its source occurrences are forgotten; it gets none in the destination | DEC-216 |
| the hint of the source targeted a moved window | cleared by `cell-remove-windows` | DEC-025 |

### Boundary conditions

- **No seat.** `entry-position` already works without one (no anchor, so
  the policy alone decides); the history writes are skipped.
- **Destination is current.** Not reachable from the commands. The windows
  are still appended to the back of the history and the focus is left alone.
- **The no-context warning** in `leave-cell` cannot fire for a container
  move: every window is in the destination before the source lets go.
- **Marks.** A mark belongs to an occurrence (DEC-153). Arriving windows keep
  theirs because their children travel. Overlapping windows keep the
  destination's and lose the source's.

### Cell docstring

`src/wm/cell.lisp` says each id "came from this cell's minter". Every cell of
a WM shares one minter (DEC-085), and a grafted container carries an id the
destination cell did not mint itself. The wording becomes "the WM's minter".

### Tests this section owes

In `t/context.lisp`, on WMs built by `make-test-wm` with a structured source
tree (its `:tree` and `:contexts` keys already take tree literals):

- the container arrives in the destination as one child and the source keeps
  only what was outside it
- a window the destination already tiles stays in place with its own marks;
  the rest arrive; all leave the source
- a window the destination floats stays floating
- when the destination holds every window, its tree and hint are unchanged
  and the source loses the windows
- the destination's hint places the container and is taken
- arriving windows carry their source marks
- the commanding seat's history gains the arriving windows at the back, in
  its source order, then never-focused windows in tree order
- a second seat gains no destination occurrence and its source focus falls
  back
- the source's hint on a moved window is cleared
- the root, a container of another tree, and `destination` = `source` change
  nothing
- `detach-from-context` still behaves as before (existing tests stay green)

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
outlined container, else the focused window. The cases follow from existing
rules, with no new ones (DEC-212):

| state | item |
|---|---|
| a container outlined | that container |
| the root outlined | the root: nothing is called |
| no outline, or a void selection | the focused window |
| a float focused | the float (no container is outlined without a focus in the tree) |
| no focus | none: nothing is called |

`window-to-adjacent` stays, used by the two attach commands only (DEC-215).

### Move and carry

`carry-window` is replaced by `carry-item`; there is one carry path for a
window and a container.

```lisp
(defun move-item (item context)
  "Move ITEM from the current context to CONTEXT: a container by
MOVE-CONTAINER-TO-CONTEXT, a window by MOVE-WINDOW."
  (if (container-p item)
      (move-container-to-context *wm* (current-seat) item context
                                 (current-context))
      (move-window item context)))

(defun carry-item (item context)
  "Move ITEM to CONTEXT, follow it there with the focus on the window that
was focused, and keep a moved container outlined (DEC-214)."
  (let ((focus (focused-window)))
    (move-item item context)
    (focus-in-context focus context)
    (when (container-p item)
      (outline-container (container-id item) focus context))))
```

`focused-window` is read before the move. For a window item it is the item,
so the window path is what `carry-window` does today. For a container it is a
window inside the container, by construction of the outline. A window the
destination already held is focused where it is (DEC-213).

| command | calls |
|---|---|
| `move-to-next-context`, `move-to-previous-context` | `(item-to-adjacent direction #'move-item)` |
| `carry-to-next-context`, `carry-to-previous-context` | `(item-to-adjacent direction #'carry-item)` |
| `attach-to-next-context`, `attach-to-previous-context` | unchanged |

The four docstrings say "the selected item: the outlined container, else the
focused window". The README's description of these keys is updated to match.

### The outline after carry

```lisp
(defun outline-container (id window context)
  "Make the current seat's selection stand for the container with ID in
CONTEXT's tree, through WINDOW; no selection when the tree has no such
container or WINDOW is not in it."
  ...)
```

It finds the container by id (`find-container`) in the tree the destination
cell stored, and sets the seat's selection to
`(selection-of container tree window (seat-stored-history seat))`.

- **By id, not by `eq`.** Stripping overlap and stamping can each hand the
  cell a new container object (RSK-011). The id is kept (DEC-085), and ids
  are compared with `equal` (DEC-090).
- **After the focus.** `focus-in-context` replaces the seat's stored history,
  and a selection applies only under the history it was made with (DEC-069).
  So the selection is made last.

The two cases where DEC-214 leaves no outline need no code of their own:

| case | why no outline |
|---|---|
| the container collapsed to one window | no container has the id |
| the focused window was overlap | it is not inside the grafted container, so `selection-of` gives nil |

After a move that stays, nothing is written. The source tree is a new object,
so the old selection no longer applies (DEC-069).

A second carry acts on the same container, because it is still outlined.

### Tests this section owes

In `t/context.lisp` (commands on a hand-built WM; STD-001: no test relies on
the default keymap):

- with a container outlined, `move-to-next-context` moves the container; the
  user stays; the seat has no outline
- with a container outlined, `carry-to-next-context` moves it, switches, and
  focuses the window that was focused
- after carry the same container is outlined in the destination, and a second
  carry moves it again
- after carry of a container that collapsed to one window, nothing is outlined
- after carry when the focused window was overlap, it is focused where it
  was and nothing is outlined
- with the root outlined, move and carry change nothing and do not switch
- with a float focused, move and carry act on the float, as before
- with no outline, move and carry act on the focused window, as before
- with a container outlined, `attach-to-next-context` attaches the focused
  window only (DEC-215)

<!-- doctrine:section sec-impact -->
## Code impact and governance

### Code impact

| path | change |
|---|---|
| `src/model/tree.lisp` | `remove-window` → `remove-item`; `tree-insert` parameter and docstring; new `tree-graft` |
| `src/model/focus-history.lisp` | new `recent-first` |
| `src/wm/context.lisp` | new `leave-cell`, extracted from `detach-from-context`; new `move-container-to-context` |
| `src/wm/cell.lisp` | docstring: "the WM's minter" |
| `src/commands/commands.lisp` | new `item-to-adjacent`, `move-item`, `carry-item`, `outline-container`; `carry-window` removed; four commands rewired; docstrings |
| `src/packages.lisp` | exports for the new names (`remove-window` is not exported) |
| `README.md` | the move and carry keys act on the selected item |
| `t/tree.lisp`, `t/focus-history.lisp`, `t/context.lisp` | the tests each section lists |
| `t/context-headless.lisp` | one case, below |
| `t/fixtures/wm.lisp` | a helper only if the tests repeat the same structured two-context WM (STD-003) |

No new shipped default and no keymap change: the existing keys gain the
behaviour. So POL-002's perturbation run needs no new row.

### Governance applied

| source | how this design meets it |
|---|---|
| ADR-003 | decisions are pure (`tree-graft`, `recent-first`, `selection-of`); the WM function only reads, applies and records |
| ADR-004 §4 | each cell's tree is normalised once per edit; the root is never collapsed |
| ADR-005, REQ-007 | membership stays per window; no window twice in a cell |
| DEC-085, DEC-090 | the container keeps its id; it is found by id with `equal` |
| DEC-096 | destination first, then the source; arrivals go to the back of the history |
| DEC-153 | an existing destination occurrence keeps its marks and layer |
| DEC-158, DEC-073, DEC-069, DEC-176 | subject, kept selection, voiding, and finding the item again |
| DEC-210 to DEC-216 | this slice's decisions, each cited where it applies |
| POL-001, STD-001 to STD-003 | zero warnings; tests supply their own keymap and state behaviour; shared helpers in `t/fixtures/` |

### For reconcile (not decided here)

- REQ-014: add a criterion that the adjacent-context move and carry commands
  act on the outlined container.
- DEC-084: "this cell's minter" → the WM's minter.
- DEC-073 and DEC-158: say what keeping the selection means when the item
  leaves the cell.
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

