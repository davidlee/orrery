# Design — selection mode: a span of siblings groups into a container

**Abbreviated, informal.** Prototype run: the decisions and the mechanism, not a
managed design. Revise in place as the work teaches; the scope it serves is
`slice-028.md`, the card is IDE-007.

## 1. The gesture, in the vocabulary we already have

`Super+slash` enters a sticky **selection mode**. Arrows extend or narrow a
**span**: a run of contiguous siblings at one level, grown out of the selection
the mode started with. A rule letter commits it. `space`, `Escape` and `Ctrl+g`
leave; leaving drops the span.

Nothing downstream learns about sets. The span becomes a container *before*
anything moves it, so `move-*`, `swap-*`, `rotate`, `mirror`, `equalise` and
`detach-window` act on it through the ordinary selection (DEC-073, IMP-076).

The anchor is the **selection**, not the focused window. That is what makes
`Super+i` (select-parent) compose: raise the selection to a container, enter the
mode, and the span covers that container's siblings while the focus stays put. A
raised selection is a span of one member, so the mode opens with nothing new on
screen.

## 2. The value, and the guard it cannot borrow

```lisp
(defstruct (seat-span (:constructor make-seat-span (selection cursor)))
  "A span: SELECTION, the seat selection it was made from, and CURSOR, the item
at its far end."
  (selection nil :read-only t)
  (cursor nil :read-only t))
```

A span holds a selection, not a copied window and levels: it stores
`(selection-of anchor tree focus history)` — the seat's own selection whenever
that stands, since the anchor is the item it names — so the anchor is one read
and the guard is the selection's own. The lifetime stays separate: a selection
persists across edits and modes (DEC-069/083), a span dies with the gesture.

**The run is derived, not stored.** The anchor is the item the selection stands
for; the run is the children of the container holding both ends, from one to the
other in sibling order (§ the landed `run-between`). So the value is two items
and everything else is a read. The earlier sketch's stored window list is not
needed for that reason, and neither is the `item-windows` it proposed: the commit
and the preview take items, so the flattening is never asked for, and
`(mapcan #'tree-windows items)`'s trap on a leaf (probed, notes) is never
reached.

But the guard is **not** `selection-level`. That answers `0` for a selection that
applies at level 0, for one whose tree is stale and for one whose history is
stale — three different things, probed. The identity test is extracted from it:

```lisp
(defun selection-applies-p (selection tree focus history)
  "Whether SELECTION stands for FOCUS in TREE under HISTORY."
  (and selection
       (eq focus (seat-selection-window selection))
       (eq tree (seat-selection-tree selection))
       (eq history (seat-selection-history selection))))
```

`selection-level` becomes `(if (selection-applies-p …) levels 0)`, and the span's
reader is the guard plus the run:

```lisp
(defun span-items (span tree focus history)
  "The items SPAN covers in TREE under HISTORY, or nil once the selection it
extends no longer applies."
  (let ((anchor (span-anchor span tree focus history)))
    (and anchor (run-between tree anchor (seat-span-cursor span)))))
```

**Standing.** `span-of (selection tree focus history)` is the one constructor the
gesture uses: it stands on the item `selected-item` names — the selection's, or
the focus once that selection no longer applies — and it answers nothing when the
item has no siblings, as the root has none:

```lisp
(let ((anchor (selected-item selection tree focus history)))
  (when (sibling-children tree anchor)
    (make-seat-span (selection-of anchor tree focus history) anchor)))
```

It stores a selection *made* for the item through the focus (`selection-of`),
not the seat's own: the anchor is then one read, not a level resolution, and
the guard is unchanged because both name the same window, tree and history.

No per-item tree check is needed: the guard already pins the tree by `eq`, so any
edit voids the span. That is the whole staleness story — read-time, no hooks. The
guard stays inside the model: the seat never asks it and neither does the span,
so `selection-applies-p` is not exported (RV-120 F-4).

Seat plumbing is the selection's *and* the mode's, in one slot (`wm/seat.lisp`): a
mode carries what it serves — `gesture`, a pending switch or a span, told apart by
`pending-switch-p` and `seat-span-p`. `seat-span` reads a span out of it; a span
is handed to `enter-mode` and cleared by `leave-mode`, so nothing enumerates
payload slots at an exit and no caller carries the order it must be set in
(RV-120 F-2).

## 3. Extend, and narrow

One step, one level, **no wrap**: a span is a run of siblings, and a run that
wrapped would not be a run. `neighbour` already takes `:wrap` (`lists.lisp:7`);
`tree-sibling` (`tree.lisp:697`) hardcodes it, so it takes `&key (wrap t)`.

**The cursor is one end of the run, so narrowing needs no extra state.** A step
moves the cursor to its next or previous sibling and the run follows it: away from
the anchor the run widens, towards it the run pops its far end. From the anchor
either arrow extends, because the anchor is then the run's near end and the step
carries the cursor out of it on that side.

Walk c → b → a, then step forward: the cursor lands on b and the run narrows to
`(b c)`, because the run reads in the tree's order while the walk reads c, b, a.
That is the case the earlier "pop the end the arrow points at" rule could not
express, and the reason the value holds a cursor rather than a list the step had
to splice. At the container's edge the step is silent, like a `move` with no room
(`commands.lisp:540`).

## 4. Commit

The commit is a selection-keeping edit, so it goes through
`edit-through-seat-selection` (`commands.lisp:300`) — **not** through the shape
`group` uses (`edit-focused-window`, `commands.lisp:575`, which sets no
selection):

```lisp
(let* ((member (first items))    ; a run is contiguous: any member will do
       (grouped (tree-group tree member items rule)))
  (values grouped
          (unless (eq grouped tree)
            (selection-of (second (lineage grouped member)) grouped focus history))))
```

`member` is the run's first item, which `tree-group` requires to be one of the
members and, since a run is contiguous, stands for the anchor: the group lands in
the same place and takes the same sum of weights whichever member names it, so
`span-grouped` resolves one item once rather than the anchor twice (RV-120 F-4).

**Why not `arrived-selection`.** It answers the outermost container *below the
root* whose windows are all among the members, and that is the wrong container
when the group sits inside a container of the same windows: grouping both tabs of
`(share-h () (tabbed () a b) d)` gives
`(share-h () (tabbed () ((share-v () a b) 2)) d)`, and `arrived-selection`
answers the **tabbed**, level 2 (probed). The next selection-aware command would
then act on the tab wrapper. The group is the anchor's parent in the new tree, so
name it directly. Its contract stays as it is; `t/selection.lisp:617` defends the
root exclusion for `outline-arrived`'s callers.

**A run of the root's own children under the root's own rule nests**, and that is
deliberate: `already-grouped-p` (`tree.lisp:545`) exempts the root on purpose — "a
container of RULE that is not the root" — because an explicit group hands back an
inner container you can select and re-rule, which is `group`'s own bargain and is
pinned in `tree-group`'s table (`t/tree.lisp`). So committing the whole of
`(master-stack () a b c)` under `m` gives the tree a container inside the root
rather than leaving it alone. The cost is a rectangle, not a shape: the inner
group carries no params, so at a root ratio of 2/3 the wrap narrowed the master
from 651 to 484 px and the tuned root ratio became moot. The nesting is wanted
(user, 2026-12-12), so the gesture keeps `group`'s behaviour; a span-only no-op at
the root would be a question of its own, decided against here.

When `tree-group` changes nothing (`already-grouped-p`, `tree.lisp:545`) — a
single member, or a run already grouped below the root — the tree comes back `eq`
and the selection is left alone.

**Fewer than two members commits nothing**, silently. The gate is the action, not
the span: a one-member span is a legitimate thing to select (the same mode is
where `split-neighbour` would live later), it just has nothing to group.

Probed on the witness at `history (a)` — `(accordion () a (tabbed () b c) d)`,
focus `a`, extend down once, commit `share-v`:

    (accordion () ((share-v () a (tabbed () b c)) 2) d)

The group takes the summed weight of its members, each keeps 1, the tabbed
subtree keeps its rule and params, `d` stays outside, focus stays on `a`, and the
selection stands for the group at level 1.

**One command, not six.** `group-span (rule)` is a plain exported function and
the mode's six letters are lambdas round it, the idiom `shape-mode` already uses
for `adjust-left-max` (RV-120 F-3). The rule letters are therefore not commands
of their own on the command table: named commands would buy IPC reachability for
a closed set of six, while one function taking a rule serves every rule a user
defines, including the ones `*rules*` does not know. `group-span` refuses a
root-only rule — a rule that wants the cell's root, which a container inside a
parent can never be — with the ordinary warning, and the span stays up so another
letter can follow.

## 5. The preview

The span's outline is **not a new chrome kind**: `rect-outline` (`chrome.lisp:830`)
already takes a rect, a width, a colour and a key function, and
`chrome-operations` (`chrome.lisp:1049`) diffs by key. The selection is shown
while spanning, and the selection outline is not: one outline at a time, the
span's. One *kind* either way: the span is the selection being made, so a span of
one and a raised selection are the same chrome, and a kind of its own would have
to be added to every list that names the selection's — the raise list included,
where the live probe of 2026-12-12 found boxes drawn and never raised (RV-120
F-1).

**One box per member, not their bounding box.** A bounding box lies: in
`(master-stack () a b c)` the box over `a` and `b` encloses all of unselected
`c`. So each member gets its own box, keyed `(:selection i edge)` for member `i`
and edge, and no `rect-union` is needed at all. Members are resolved the way the
picture resolves them:

**`shown-item-rect` is the one resolver** (`chrome.lisp`), whatever kind of item
is asked for: the visible entry rect of a container, else its item rect, else the
box of the strip it is folded to — `subject-bar` finds a bar by subject, so the
container's own folded strip answers for the container and no window is resolved
to a container's strip (RV-120 F-5). One function, one lookup order, and
`container-outline-rect`, `shown-window-rect`, `shown-container-rect`,
`styled-rect-outline` and `rects-bounds` are all gone with it.

**`selection-outline (plan bars items)`** resolves each item and frames it: four
strips of the style's selection width and colour, keyed `(:selection index edge)`.
The index is what a run needs and a lone container ignores, so there is one
key function, one outline, and no seam between them. `desired-chrome` takes
`outlined`, a list of items, instead of a selected container plus a `:span-items`
the two of which were mutually exclusive: `wm-desired-chrome` (`wm/wm.lisp:630`)
passes the span's run when one is live, else the selected container as a list of
one (`outlined-items`).

The outline is *raised*: `raise-operations` ends with the selection's strips, then
a drag's, because a bar's surface covers its whole frame and a ring covers its
edge, so an unraised box is drawn and never seen — the user's live probe of
2026-12-12 saw exactly nothing with `inner-gap 0` and clipped boxes otherwise.
Under one kind the omission that caused it is not expressible.
Two shapes fall out and are accepted:

- a span inside a `tabbed` parent shows only the active pane, because a tab's
  children publish no item rects — the gap in § 6;
- a span over an `overlay`'s children shows coincident boxes, i.e. one box round
  the tile: nothing is claimed that is not so, and the user asked for monocle to
  stay usable without visual feedback.

The preview is the primary seat's, like the selection outline (IMP-075): an
invoking seat that is not the primary draws nothing.

## 6. Boundaries

- **No wrap, no climb inside the mode.** Climbing is `select-parent`'s job
  (IDE-007 decision 3): raise, then enter, then span (§ 1).
- **No click-to-select, no marks, no non-contiguous sets** (IDE-002).
- **A click ends the gesture.** The guard in § 2 kills the span at read, but the
  sticky keymap would stay up and do nothing. `end-gesture` (`wm/mode.lisp`) is
  the one answer to "something replaced the gesture": leave the mode when what it
  serves is a pending switch or a span, discard it uncommitted (DEC-132), and
  leave any other mode up. `user-focus`, `focus-sibling` and `enter-context` call
  it instead of each spelling out which payload slots to clear — the exits that
  disagreed are how `focus-sibling` used to keep a dead span and its mode (RV-120
  F-2). `enter-mode` leaves the mode already up, unconditionally, so DEC-058's
  "every way out goes through `leave-mode`" holds for the whole class. A mode
  carries its gesture in one slot and `leave-mode` clears it, one writer.
  A context switch therefore leaves a pending switch's mode where it used to
  clear the switch and leave the mode up: the same gesture over a different cell's
  tree is worse than none (user, 2026-12-12).
- **`overlay`: allowed** (user, 2026-12-11, softly): the boxes coincide, nothing
  lies, and monocle's users are used to going without visual feedback. A float
  with the focus does nothing — there is no tree.
- **`tabbed`: allowed**, and the bar gets no highlight in this cut: a follow-up
  card, for a secondary highlight over the spanned tabs' entries (IMP-067's
  ground).
- **Partial same-rule nesting is allowed.** It is how you group neighbours that
  already sit in a container of the rule you ask for; `already-grouped-p` no-ops
  the one case that would change nothing. The cost is the doubled gap of a nested
  container, and the live look judges it.
- **The keys**: `Super+slash` enters (`"Super+/"` does not parse, probed);
  arrows extend or narrow, `Super`-modified ones too, as `group-mode` binds both;
  `m h v o t a` commit to the rule of that letter over `*RULES*` — six lambdas
  round `group-span` (§ 4) — and `space`, `Escape` and `Ctrl+g` leave.
  The entry command is `start-span`, the mode `selection-mode`: the mode is the
  slice's name, the command does what it says (RV-120 F-7).

## 7. Corrections to the record, and to this sketch

Review (2026-12-11) found three structural faults, all reproduced here before
accepting them; the sketch changed in § 2, § 4 and § 6.

- **`selection-level` cannot be the span's guard** (it answers 0 for a valid
  level-0 selection, a stale tree and a stale history). Extracted
  `selection-applies-p` (§ 2). This replaced the sketch's earlier "wrap the
  selection and reuse `selection-level`", which was wrong.
- **"The outermost container below the root" is not always the group.** Grouping
  both tabs inside a tabbed container leaves the group one level *below* the tab
  wrapper, and `arrived-selection` names the wrapper (§ 4, probed).
- **A mode swap bypassed `leave-mode`**, so a span could outlive its mode with the
  keymap changed underneath it (§ 6).
- **`tree-group`'s docstring and IDE-007's "grouping takes windows"** are both
  wrong: it takes containers, and keeps a container member's subtree, params and
  weight. Docstring only; the code already does it.
- **IDE-007's "same-rule wrapping preserves on-screen geometry"** is wrong.
  Weights and membership are preserved; rectangles are not, because the nested
  container carries its own gaps.
- **IDE-007 decision 6 ("a span below two members commits nothing")** moves from
  the selection to the action (§ 4), on the user's ruling.

Code review (RV-119, after the implementation) found the record describing a model
the code does not have: a stored `items` list, an `item-windows` that never landed,
and a three-branch narrowing rule that cannot be executed (an append past the
anchor leaves the anchor interior, which its own first branch cannot read). § 2 and
§ 3 now state the landed cursor model; § 4 gained the root case and its measured
cost.

A second review (RV-120, after that repair) found the repair had left its own
seams, and this sketch has moved again in § 2, § 4, § 5 and § 6:

- **A second outline kind contradicted § 5's own first sentence.** A span drew
  through `:span` where the selection drew through `:selection`, so the raise
  list that a bar's surface and a ring's edge make necessary could be, and was,
  incomplete. One kind, one index, one outline (§ 5).
- **"State that dies with the mode" was spelled out at every exit**, and the
  exits disagreed. One gesture slot, one `end-gesture` (§ 2, § 6).
- **Six generated commands stood in for one function with an argument**, and a
  rule the user defines could not reach the gesture without an internal. One
  exported `group-span` (§ 4, § 6).
- **`span-of`'s assembly moved without simplifying**, and the commit resolved the
  anchor twice; `selection-applies-p` outlived its last caller outside the model
  (§ 2, § 4).
- **`shown-item-rect` had three shapes for one lookup**, and the bounding box it
  took was over a list of one (§ 5).
- The span's chrome tests sat in two blocks 800 lines apart; they are now
  `t/span-chrome.lisp`.

## 8. What the prototype cannot answer

Whether the span *reads*: whether one box per member is legible over a tile plus
a folded strip (against the seam a bounding box would avoid), whether the arrows
feel like widening a selection rather than moving one, whether narrowing toward
the anchor is the expected step, whether `< 2` remaining silent teaches or
confuses, and whether the committed picture matches the preview — the gaps are
the risk. All of it is the VH step, hot-loaded, with the user looking.
