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

A span **wraps** the selection it extends instead of copying its window, levels,
tree and history: the anchor comes free, and the lifetime stays separate (a
selection persists across edits and modes, DEC-069/083; a span dies with the
gesture).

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
gesture uses: it stands on the item the seat's selection names, or on the focus
when that selection no longer applies, and it answers nothing when the item is the
root — a root has no siblings, so it runs among nothing.

No per-item tree check is needed: the guard already pins the tree by `eq`, so any
edit ends the span. That is the whole staleness story — read-time, no hooks.

Seat plumbing is the selection's, one slot over (`wm/seat.lisp:53-64`): an opaque
`%span` slot, read with `seat-span`, written with `(setf seat-span)`.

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
(tree-group tree anchor items rule)          ; tree.lisp:558
(selection-of (second (lineage new-tree anchor)) new-tree focus history)
```

`anchor` is the selected item, which `tree-group` requires to be one of the
members; `items` is the span in sibling order.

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

## 5. The preview

The span's outline is **not a new chrome kind**: `rect-outline` (`chrome.lisp:830`)
already takes a rect, a width, a colour and a key function, and
`chrome-operations` (`chrome.lisp:1049`) diffs by key. The selection is shown
while spanning, and the selection outline is not: one outline at a time, the
span's.

**One box per member, not their bounding box.** A bounding box lies: in
`(master-stack () a b c)` the box over `a` and `b` encloses all of unselected
`c`. So each member gets its own outline, keyed `(:span i edge)` for member `i`
and edge, and no `rect-union` is needed at all. Members are resolved the way the
picture resolves them:

- a window: its item frame or folded strip, from `plan-item-rects` and
  `folded-container-rects` (`chrome.lisp:401`, `:410`);
- a container: its visible entry rect — the step `selection-outline` holds today,
  extracted as `container-outline-rect` — else the box of the strip it stands by,
  which is the one `folded-container-rects` entry among its windows.

`shown-item-rect` resolves a member either way. The style, width, colour and
no-room rules live once, in `styled-rect-outline`, which frames one rect and
leaves the keys to its caller: `selection-outline` passes `selection-key`, and
`span-outline` owns the index, closing over it with `span-key` to key
`(:span i edge)`. `selection-outline` keeps its container argument, reading
through `container-outline-rect`, so no caller changes. `wm-desired-chrome`
(`wm/wm.lisp:630`) picks: the span's outline when a span is live (`:span-items`,
the run's items), else the selection's. Both are *raised*: `raise-operations` ends with the
selection's strips, a span's boxes, then a drag's, because a bar's surface covers
its whole frame and a ring covers its edge, so an unraised box is drawn and never
seen — the user's live probe of 2026-12-12 saw exactly nothing with `inner-gap 0`
and clipped boxes otherwise. The span wears the selection's raise priority for
the same reason it wears its width and colour: it *is* the selection being made.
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
  sticky keymap would stay up and do nothing. `user-focus` (`wm/seat.lisp:105`)
  already leaves the mode to discard a pending switch; it also leaves it when a
  span is live. And because `enter-mode` replaces the keymap without passing
  through `leave-mode`, it now leaves the mode first when one is up — restoring
  DEC-058's "every way out goes through `leave-mode`" for the whole class, so a
  mode swap cannot strand a span either. The span is cleared in `leave-mode`,
  one writer.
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
  `m h v o t a` commit to the rule of that letter over `*RULES*`; `space`,
  `Escape` and `Ctrl+g` leave. Six named commands from a macro beside
  `define-side-commands` (`commands.lisp:596`), so the keymap binds symbols and
  the command table can list them.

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
cost; § 5 names `styled-rect-outline`.

## 8. What the prototype cannot answer

Whether the span *reads*: whether one box per member is legible over a tile plus
a folded strip (against the seam a bounding box would avoid), whether the arrows
feel like widening a selection rather than moving one, whether narrowing toward
the anchor is the expected step, whether `< 2` remaining silent teaches or
confuses, and whether the committed picture matches the preview — the gaps are
the risk. All of it is the VH step, hot-loaded, with the user looking.
