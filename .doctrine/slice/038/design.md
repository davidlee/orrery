# Design: floating containers

A sketch, not a managed design run. Corrected in place as the code teaches.
"Probed" means run against the model on 2026-12-17, from a script outside the repo.
"Read" means read from the code and not run.

## 1. Which tree holds the focus

An entry's item is the tree.

| The focus is | The tree the selection functions are given |
|---|---|
| a tile | the cell's tree, as now |
| in a floating container | the entry's container |
| a plain float | the entry's window: a tree of one item |

`call-with-selection` supplies it. In `src/model/selection.lisp` only `selection-in-tree`
changes (corrected 2026-12-18): a float may shed its root when it settles, which the cell's
tree never does, and a selected root then stands for the new one.

**Probed.** With a floating container as the tree and its root selected, the selected
unit is the root. `select-parent` stops there and `select-child` returns to the window.
Swap, promote and resize change nothing, `move-*` answers `:no-subject`, `unwrap` answers
`:root`, and `cycle-rule` changes the rule inside. With a bare window as the tree, all of
them return it unchanged and none signals.

So *the whole float is selected* is one test: the selected unit is the tree, and the tree
is an entry's item. Two commands ask it:

- `move-*`: whole float selected, move the box; otherwise edit the tree.
- `grow-*`, `shrink-*`: need no test (corrected 2026-12-18). They move the edge inside the
  float, and the box's when no container in it moves that edge, as for a whole float.

**The eight `float-focused-p` guards stay as they are** (corrected 2026-12-17; the first
sketch dropped them, as the RFC expects). The test asks whether the focused window *is* an
entry's item, so it is true of a plain float only, and a window in a floating container
passes it with no third case. Dropping them would break tests that rule a plain float
inert: `select-parent` would replace the seat's selection, `start-span` would enter its
mode, and `focus-sibling` would end a pending switch. No selection spans two trees.
(2026-12-18, later: `split` lost its guard, since the user ruled that it groups a plain
float with the next window. Seven are left.)

`cycle-root-rule` still names the tiled root. A root-only rule is refused inside a float,
because `root-only-refused-p` compares with the cell's own root (read).

## 2. Writing it back

One writer, `edit-focus-tree`, stores an edited tree where it came from: the cell's tree
through `edit-tree`, or the entry through `edit-floating`.

`edit-floating` gains three duties, since it is the only writer of the list:

- stamp ids on containers, as `edit-tree` does;
- drop an entry left empty, and turn one left with a single window into a plain float
  that keeps the box (R7);
- remember a box only for a window that floated alone and no longer does.

Two corrections to the handover, both probed:

- **Finding an entry by container id fails.** `move-up` on a window in a side-by-side
  float wraps the root in a new container, which has a new id. The writer has the old
  item in hand and replaces that. Anything that must outlast an edit finds the entry by
  a window it holds.
- **R7 is nearly `normalise-child`,** but that drops the box, and it keeps a tabbed
  container of one window. R7 makes no exception for the rule, so the step tests for one
  window.

## 3. Who holds a window

`floating-entry` answers today for "the entry that is this window" and "the entry that
holds it". They become two functions. `plan-layer`, `cell-holds-window-p`,
`without-windows`, `occurrence-child`, `suppressed-windows` and the floor of
`floating-order` ask the second. `plan-layer` has some 15 callers, which then need no
change of their own.

## 4. Floating and tiling

`toggle-floating` takes the selected items, not their windows.

| Selected | Result |
|---|---|
| a container in the tiles | floats as one, its box lifted from where it was drawn |
| several siblings in the tiles | float as one, in a box round them, arranged as they were (user, 2026-12-18; the first sketch floated each by itself) |
| a whole floating container | becomes tiles as a group, where a new window would go (DEC-183) |
| a window or inner container in one | becomes a tile or a tiled group (R3) |
| the cell's root | its children float as one, with the root's rule; a scrolling root is refused |

Not by `toggle-floating`: a plain float with a split on it takes the next window into its
box, so the two become a floating container (DEC-349, § 8).

Today a selected container floats as separate windows, so the first row changes a
command in use. `IMP-093` asks for it.

## 5. The picture: what to look at first

`show-floating` already lays an entry out with `item-entries`. It starts to keep the
container entries that returns, and passes the history, so a tabbed float opens the right
child.

```
 tiles ─────────────────────────────┐
 │        ┌──────────┬──────────┐   │
 │        │ a        │ b  focus │   │   one box, one shadow round it
 │        │          │  ring    │   │   children as in a nested container
 │        └──────────┴──────────┘▒  │   no extra title for the group
 │         ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒  │
 └──────────────────────────────────┘
```

- **Children** look as they do in the tiles: their own titles when titles are on, a tab
  bar for a tabbed container, a ring on the focused window.
- **Shadow:** one round the box. Drawn per window, as floats have it now, each would fall
  on its neighbour.
- **Gap inside:** none. Floats, plain ones too, have no gaps whatever the tiles have (user,
  2026-12-18, `notes.md`).
- **Stacking:** a float and all its chrome are one unit, ordered by the most recent
  window inside (DEC-182). Within it the order is the tiles' order.
- **Folded:** the whole float is one bar, as a folded plain float is.

### Drawing it as a picture of its own (built in step 4)

Eight places in `src/model/chrome.lisp` ask whether a window is tiled or floating, and a
window in a floating container wants the tiled answer in nearly all. Rather than change
each, derive chrome per *picture*, as DEC-260 does per tier:

```
plan ─┬─ the tiles and the plain floats, as now ──────> chrome, stack
      └─ each floating container: a plan whose tree is ─> chrome, stack
         that container, with no floats
```

In such a plan every window is a tile, so seams, cuts, the shared tab bar's frame and
`item-style` (which counts levels from `plan-tree`) come out right, and one float's bars
cannot cut another's. `desired-chrome` and `stack-operations` are where the split goes.
Two things are extra: the stack must raise every visible window of the float, not the
focused one alone, and the one shadow round the box. The flat plan stays what hit testing,
neighbours and zoom read.

## 6. Set aside

- **A lineage that spans two trees,** each level knowing where it is stored. The RFC
  supposed it. § 1 needs none of it. An embed still may, since its leaf has siblings in
  the host.
- **A struct for a floating tree.** The entry is already a `child` with a box (DEC-189).

## 7. Deliberate edges

- Dragging any window of the float moves the whole float. R6 rules a swap, later.
- `group-*` from a float does nothing across floats; inside one it works.
- Moving a container or a run out of a float to another context is refused, with a message.

## 8. Added after the sketch

Corrected 2026-12-18 at reconcile (RV-247 F-5). Each was ruled by the user while the run
went on; the decisions are DEC-347 to DEC-355.

- **Saved across a restart** (format 9, DEC-353). A floating entry's item is encoded as a
  tree child is (`encode-children`), checked by `item-problem`, rebuilt by
  `children-from-saved`. Format 8 is read unconverted. A float that lost windows settles by R7.
- **A split plain float** (DEC-349). `entry-site` (first `followed-tree`, renamed by
  RV-245 F-3) answers where a new window following the focus enters: for a plain float
  carrying the cell's split hint, a container of that window alone, with its marks, so the
  hint places the new window as in any tree.
- **A run floats as one** (DEC-350). `floated` builds a `run-container` in a box round its
  tiles, keeping its container's rule unless `run-rule` says otherwise (a scrolling strip
  becomes side by side, a master-stack's stack alone a column). Tiled again it is a group.
- **The resize drag** (DEC-355, RFC-003's `drag-resize` row). `grow-edges` takes, per edge
  the grid picks, the `drag-edge` of the container in the float that owns that exact edge,
  else the box's side. One `:grow` writes the box, then the float's tree through
  `edit-holding-tree`, and stays live only while that tree is `eq` the one it last wrote.
- **An overlay takes one window** (DEC-351, RV-245 F-12). `pin` or `send-to-pad` on a
  window of a floating container takes it out; it arrives as a plain float in its own
  geometry, and the container settles by R7.
- **A title-bar press inside a container** focuses and starts no drag (`press-bar-region`).
  It is R6's, deferred (DEC-352).

## Settled by the user

**The sketch is agreed** (user, 2026-12-18).

**Floating with the cell's root selected** (user, 2026-12-18): its children float as one
container with the root's rule, and an empty root stays. A scrolling root is refused, since
that rule works only at a cell's root.

`IMP-180` (the plan's floating input stops carrying a second copy of each box)
goes first, as its own work by another agent (user, 2026-12-17). The floating list this
design speaks of is then one list of `child`, in the cell and in the plan.
