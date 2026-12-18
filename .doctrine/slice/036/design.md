<!-- doctrine:section sec-1 -->
## What changes, and where the boundary sits

A window can be minimised: it shrinks to its bar and stays where it is. Today the only ways to put a window aside are to detach it from the context, or to bury it in a tabbed or accordion container.

What the user sees depends on where the window is:

| Where | Name | Result |
|---|---|---|
| a float | shade | only its title bar stays, at the same place |
| a tile whose siblings lie above and below it | fold | a horizontal bar stays in its place, and the open siblings share the height it gave up |
| a tile whose siblings lie to its left and right | shelve | a vertical bar stays in its place, and the open siblings share the width it gave up |

A container can be minimised too. It becomes one bar for everything inside it. One command detaches every minimised window of the current context at once.

Minimising is a mark on one occurrence of a window or container, in one context. The same window can be minimised in one context and open in another.

```mermaid
flowchart LR
  act["command, double-click,<br/>client request"] --> mark[":minimised mark<br/>on the child"]
  mark --> predicate["suppressed windows<br/>(pure)"]
  mark --> rules["rules: a bar's extent<br/>for a minimised child"]
  predicate --> focus["focus, history,<br/>navigation, zoom"]
  predicate --> sizes["no size proposals"]
  rules --> plan["plan: strip placements"]
  plan --> bars["bars drawn and pressed"]
  bars --> restore["click: restore and focus"]
  restore --> mark
```

The mark is the only new stored layout state. Every other effect is derived from it when the plan is evaluated or the focus is resolved.

Out of scope: what a bar shows beyond its present label, the minimised glyph included (IMP-118), restoring movement mode (IMP-166), titles on floats by default (IMP-171), pickers, a panel in the shell, migration of old restart files, and several outputs.

Some terms used below:

- A child is **minimised** when it carries the mark.
- A window is **suppressed** when it, or any container above it, is minimised.
- A child is **open** when it is not minimised.

<!-- doctrine:section sec-2 -->
## The mark, and who is suppressed

### The mark

Marks are a property list on a tree child or floating entry. The keys today are the two zooms, `:maximized` and `:fullscreen`. A third key, `:minimised`, joins them, with the value `:on` (DEC-325). Absence means not minimised. `:off` is also valid and means the same, because `marks-p` checks values without regard to key; orrery itself writes `:on` or removes the key.

Minimised is not a zoom. The type `zoom` keeps its two members, so nothing that loops over zooms sees the new key. A wider type names what a mark's key may be:

```lisp
(deftype mark-key () '(or zoom (eql :minimised)))
```

`marks-p` and `with-mark` check against `mark-key` instead of `zoom`. `toggled-marks` stays about zooms.

Containers may now carry marks, which has one consequence. `reitem`, which rebuilds a child around a changed item, drops all marks when the item is a container. Every edit below a minimised container would therefore open it. `reitem` is changed to keep `:minimised` on a container child and still drop zooms, which have no meaning there.

What each edit does to the mark:

| Edit | The mark |
|---|---|
| an edit inside a minimised container | stays on the container |
| a minimised container collapses into its last child | moves to that child |
| move or swap within a context, float or tile | travels with the window or container |
| group a run | members keep theirs; the new container has none |
| unwrap a container | the container's mark goes; its children keep their own |
| move to another context | removed, also from everything inside a moved container |
| attach to another context | the new occurrence starts open |
| detach | goes with the occurrence |

The row for a move to another context is a reading of "arrivals land visible" (DEC-326, scope): a container moved to another context arrives with nothing inside it minimised. The removal belongs in `move-to-context` and `move-items-to-context`, which carry all marks today. It cannot go in `fresh-child`, which moves within a context use as well.

### Suppression

One pure function in `src/model/tree.lisp` answers who is suppressed, and every reader uses it (DEC-328):

```lisp
(defun suppressed-windows (tree floating)
  "The windows of TREE and FLOATING that are minimised or lie under a
minimised container, in tree order then stored order."
  ...)
```

It is not a visibility test. A window behind another tab is hidden but not suppressed, and a shaded float is suppressed though its bar is in view. Nor does it ask which layers are shown (SL-035, layer visibility): a minimised float stays suppressed while its context's floats are hidden.

Minimising changes no membership. `owned-windows` and `held-windows` treat a suppressed window like any other: the cell owns it, draws its bar, and takes presses on it. The bar of a float in a hidden layer is hidden with the layer.

The focus history is filtered at one point. `seat-focus-history` already drops windows the cell does not own. It now drops suppressed ones as well. The plan, the active child of each container, the zoom subject, the camera, the target for an arriving window and the focus fallback all read this list, so they agree without a check of their own. The stored history is left whole, and a restored window takes its old place in it.

Five readers choose a window, or the cell that has the keyboard, without going through `seat-focus-history`. Each needs the same rule:

| Reader | Change |
|---|---|
| `pending-candidate` | answers NIL for a suppressed occurrence. It is resolved at every read, so the preview ends as soon as its window is suppressed |
| `switch-occurrences` | leaves suppressed occurrences out of the switcher |
| `summon-target` and its fallback `front-float` | skip suppressed floats, so summoning a pad focuses its next open float, or nothing when there is none |
| `next-tier-window` and `cell-window` | skip suppressed windows, in the history and in the layout's own answer |
| `departed-cell-p` | a pad or the pins keep the keyboard only while the seat remembers an open window there |

Other readers of the stored history compare it, save it, or put arriving windows in order. They choose no focus and do not change.

Three fallbacks do not come from the history and need the open-child rule stated:

- `recent-child` falls back to the first child. It now falls back to the first child that is not minimised and has an open window in it, then to the first that is not minimised, and then to NIL. So a tabbed container never hides an open window behind a group whose windows are all minimised, and such a group still shows its bars when nothing else is open.
- `active-leaf` and the bar label accept a container with no active child.
- `active-occurrence` ends with the topmost float. It ends with the topmost open float.

One reader must not lose suppressed windows: `floating-order` stacks floats by history and puts unknown ones at the bottom. With the filtered list, shading a float would drop its bar beneath every other float. The plan therefore also takes the owned history before suppressed windows are dropped, for stacking, and a shaded float keeps its place. Section 4 says how that list reaches the plan.

Invariants:

1. No suppressed window is ever a seat's keyboard focus, a container's active content or a zoom subject.
2. Minimising and restoring a window leaves the tree, weights, widths, floating box, zoom marks and stored history as they were. Today `tree-set-marks` normalises the whole tree, which could collapse a container elsewhere that a restored session had kept. It is changed to write through `replant-child`, which rebuilds only the path to the child. The zoom marks use the same function and gain the same property.
3. A context in which every window is minimised has no focus, and a press on the bar or tab of any minimised child it shows still opens it, a container's included. A window with no bar, under `overlay` or where there is no room for one (section 3), is reached by command. When that context is a pad or the pins, the keyboard returns to the current context, as it does today for one with no focus.

<!-- doctrine:section sec-3 -->
## How tiles make room

### One split, used by every sharing rule

Today `share` splits a rect along one axis by weight. It becomes a split with two kinds of child (DEC-316): a minimised child takes a fixed extent, and the open ones share what is left by weight, all in child order.

```lisp
(defun bar-extent (params extent count)
  "The extent one minimised child takes of EXTENT shared by COUNT children:
the bar and the room around it, at most an equal share; 0 without a bar. The
room is negative where boxes share a border, and a thinner bar then takes 0."
  (let ((height (getf params :bar-height 0)))
    (if (plusp height)
        (max 0 (min (+ height (getf params :bar-room 0)) (/ extent count)))
        0)))
```

The cap keeps the arithmetic exact and leaves every open child some space, however many bars there are. The floor at 0 matters where boxes share a border: the room is then negative, and a bar 2 high between boxes that share a 3-pixel border would otherwise take -1. With every child minimised, the bars lie at the start of the rect and the rest is empty.

The extent is exact, but the drawn bar may not be. Each edge of a tile is rounded, halves to even. When the bar and its room add up to an odd number and the tile starts on a half pixel, the two edges round different ways, and the bar is drawn one pixel thinner or thicker than `:bar-height` (IMP-176).

Two cases leave a minimised window without a bar. A style with `:bar-height` 0 asks for none, so the child takes no space. And where the cap leaves less than the room around a bar, nothing is left to draw, as happens today to any tile too small for its insets. Commands and queries still reach the window.

A rule receives the bar's size as a parameter and still never reads the style. The existing trait `:style-params` supplies two values to `share-h`, `share-v`, `master-stack` and `run-h`:

- `:bar-height`, the style's bar height. A container's own `:bar-height` parameter wins, as for every style parameter.
- `:bar-room`, the insets a tile has along an axis. A strip fills the inset box of its tile, so the tile must be larger than the bar by this much.

A new trait, `:collapses`, says that a rule places its minimised children itself (DEC-316). All the built-in rules declare it. Most of them answer for such a child with a placement that is a strip request; `tabbed` and `overlay` answer with a hidden one, as the table below says. The evaluator already knows how to turn one into a bar with no visible content.

A rule's placements are in child order, one for each child, because the evaluator pairs the two lists by position. It checks only that the lengths agree.

### Rule by rule

| Rule | A minimised child |
|---|---|
| `share-h` | a narrow column with a vertical bar |
| `share-v` | a row with a horizontal bar |
| `run-h` | a narrow column with a vertical bar; `run-extent` sums the real widths, so the camera's range stays right |
| `accordion` | one of its ordinary folded strips, never the open child; all minimised gives strips from the start |
| `tabbed` | still a tab; its content is never shown |
| `overlay` | hidden, with no bar; commands and queries still reach it |
| `master-stack` | a row in a side column, below |
| any other rule | a bar at the top of the slot the rule gave it |

The last row is for rules without the `:collapses` trait. After such a rule has answered, the evaluator replaces the placement of each minimised child by a bar at the top of its slot, even when the rule had hidden the child. A rule written in the user's config therefore works without change, though it frees no space.

A container that is open but holds only minimised children keeps its space.

### Master-stack

The master is the first open child (DEC-343). The other children are dealt left and right in child order under `:left-max`, minimised ones counted, so minimising a window does not shuffle the others between columns.

A side column is laid out only while it holds an open child. This gives three cases:

| Open children dealt to | Columns |
|---|---|
| both sides | left, master, right |
| one side | the master and that side, which holds every other child in child order |
| neither | one full-width column of all children in child order, the master taking what the bars leave |

```
left-max 1, children A B C D

all open             B minimised          B C D minimised     A minimised
+---+-------+---+    +-------+-------+    +---------------+   +-------+-------+
|   |       | C |    |       |== B ==|    |               |   |       |== A ==|
| B |   A   +---+    |   A   |   C   |    |       A       |   |   B   |   C   |
|   |       | D |    |       +-------+    |====== B ======|   |       +-------+
|   |       |   |    |       |   D   |    |====== C ======|   |       |   D   |
+---+-------+---+    +-------+-------+    |====== D ======|   +-------+-------+
                                          +---------------+
```

In the last picture B is the master. A is dealt to the left column, which then holds no open child, so A's bar joins the right one.

Two readers are needed, because dealing and laying out now differ:

- `master-columns` keeps its name and answers the dealt columns. `master-stack-refit`, `master-stack-mirror` and `column-top` read it, since they decide what `:left-max` means.
- `master-stack-columns` answers the columns laid out. `master-stack`, the step handler, the edge-move handler and `master-stack-run-edge` read it, since they act on what the user sees.

`master-stack` today emits the master's placement first and then the columns, which is child order only while the master is the first child. It must put each placement back at its child's position. Otherwise the master's rect would go to a bar that stands before it.

`master-stack-refit` and `master-stack-beside` take the first child for the master, and take the rest for the others. Both ask `master-columns` instead. `with-left-count` and `left-max-adjusted` only count the others, and one less than the children is still right.

**The order hazard.** Several edits rebuild the children as `(cons master (append left right))`, which assumes that the master is the first child. With a minimised child before it, a resize would reorder the tree. One helper replaces every such rebuild:

```lisp
(defun with-master (master others index)
  "OTHERS with MASTER inserted at INDEX, or before their first open child when
that comes sooner, so that MASTER is still the first open child."
  ...)
```

INDEX is the master's place before the edit. An edit that only changes weights then leaves the order as it was, and a mirror cannot promote another window to master.

With every child minimised there is no master. The step, edge-move and mirror handlers then change nothing.

A mirror keeps the master and the columns the user sees. When bars stood before the master, mirroring twice brings the columns back, but not always the bars: they may end after the master, and of two such bars one can still stand before it (RV-235). Restoring a bar that ended after the master then puts it in a side column, where before the mirrors it would have become the master. This is accepted: child order says both who is master and who stands where, and the visible layout is the one to keep.

`column-top` gives the position that puts an arriving window at the top of a side column. An arrival placed before the master would become the master, so the position is always after it. With *m* bars before the master, *n* children before the arrival, and the left count taken for *n* others:

| Side | Position | Exists when |
|---|---|---|
| left | just after the master | the left count is above *m* |
| right | after the child at index max(left count, *m*) | the left count is below *n* |

With *m* = 0 this is today's rule. When the position does not exist, the arrival goes in `:first`, as today: it is open and first, so it becomes the master. This happens on the left when bars before the master already fill the left column. That column is not laid out, so the arrival still appears at the left edge, where it was sent.

The table describes a master that stays. When the last open window leaves a group that stands as the master, what stays behind decides:

| The group left behind | The window that left |
|---|---|
| collapses into its one minimised child, which is then a bar | takes the group's place, just after that bar, and becomes the master, whichever side it was sent to |
| is still a container, and so an open child | arrives by the table above. The group stays the master, showing its bars, unless that side has no position: the window then goes before the group and becomes the master, as today |

In the first case the table would put a window sent right beyond the left column, and a window of that column, which nobody moved, would become the master. `climb-beside` therefore tells the beside handler which child is leaving, and `master-stack-beside` asks whether the master will be minimised without it.

### Moving past a bar

A window moves past a minimised neighbour in one step, as it does past a window. It never enters a minimised container, where it would vanish: `take-step` treats one as a window. `entry-predecessor`, which says where a window enters a container and which one the master trades with, chooses among the open children.

### Resizing beside a bar

An edge next to a minimised child moves the boundary between the nearest open windows on either side. `trade-edge` and `run-move-edge` look for the nearest open sibling instead of the next one, and a minimised child's own edges do not move.

Where weights divide the space, they now divide only what the bars leave. Under a rule with `:collapses`, `trade-weight` therefore totals the open children's weights. Under any other rule a minimised child keeps its slot, so the total still counts it. And `owner-extent`, which turns pointer motion into a fraction, must give the extent that fraction is of:

| Edge | Moves | Extent |
|---|---|---|
| between two children of `share-h` or `share-v` | weight | the content less its bars |
| between two children of a rule without `:collapses` | weight | the whole content |
| `:top` or `:bottom` in a master-stack side column | weight, in that column | the content less that column's bars |
| the master's divider | `:ratio`, a share of the whole width | the whole width |
| a `run-h` column's edge | `:width`, a share of the viewport | the whole width |

Subtracting the bars everywhere would make the last two edges run ahead of the pointer. So `owner-extent` also takes the child whose edge moves. A function beside the edge handlers, `weight-sharers`, answers the children that trade weight at that edge, or NIL when the edge moves a ratio or a width. Only the bars among them are subtracted, and only under a rule with `:collapses`.

### Swapping

A minimised tile keeps its slot. The swap commands can trade with it, and the mark travels with the window. A dragged tile cannot be dropped on a bar, as today it cannot be dropped on a folded strip: `hit-tile` finds visible tiles only. In a master-stack, trading the master for a later bar makes the next open child the master.

### Where this meets SL-037

SL-037 (scrolling that slides) has a locked design and is expected to land first. It lets `moved-plan` shift the tiled layer of a finished plan, and it moves a bar when the bar's subject is tiled. Vertical bars need nothing more from it. It leaves `run-h` and `run-extent` alone, and this slice changes both, so that a bar's real width is counted. `show-camera` gives `run-extent` the container's own parameters, which lack the two bar values. It must give it the ones the rule was called with (`rule-call-params`), or the camera would stop short of the last bars. Section 6 covers the drag code that both slices change.

<!-- doctrine:section sec-4 -->
## Bars, and floats that are shaded

### Vertical bars

A bar request gains an orientation (DEC-324):

```lisp
(defstruct (bar-request ...)
  kind                        ; :title or :strip
  height
  (orientation :horizontal))  ; or :vertical
```

The orientation is copied to the published bar, and from there to the chrome item. The direction follows the axis along which the child collapsed: `share-h`, `run-h` and a horizontal accordion ask for vertical bars where the strip is narrow.

A vertical bar is the horizontal picture, turned. The picture is composed as if the bar were lying down, with width and height exchanged, and the painter turns it once before the existing steps run. `paint` takes the orientation as an argument, and its one caller in `src/wm/chrome.lisp` passes the item's:

```lisp
(when (eq orientation :vertical)
  (cairo-translate context 0 height)
  (cairo-rotate context (float (/ pi -2) 1d0)))
```

Text reads from bottom to top. There is no new paint step and no text direction. `src/foreign/cairo.lisp` gains the two bindings. A spike has shown that the turned text is legible (`.doctrine/state/slice/036/spike/`).

Two details follow from the turn:

- A bar leaves out the border it shares with the bar after it. In a turned picture the screen's right edge is the picture's bottom, and the screen's bottom edge is its left. `bar-item` maps the sides before it asks for border steps.
- `same-chrome-content-p` compares the orientation. A bar can turn without changing its size.

A vertical strip has one press region over its whole box, as a horizontal one has.

### Colour

A style gains one pair, `:bar-minimised`, a fill and a text colour, for every minimised bar and tab (DEC-346). Unset, a minimised bar uses `:bar-inactive` and a minimised tab uses `:tab-inactive`. The published bar, or the tab within it, says whether its subject is minimised, and `state-colours` and `tab-colours` read that.

### The label of a container's bar

A container's bar is labelled with its most recent open window, which is not always what a press focuses (DEC-331). With every window inside minimised there is no open one, and the label falls back to the most recent by the stored order, then to the first in tree order. One function in `src/model/plan.lisp`, `bar-caption-window`, answers this for labels.

A bar's press region also names a window, and says whether the bar is that window's own title (`title-p`), as against a tab or a folded strip. Today there is no region when that window is missing. Since `active-leaf` can now be NIL, a container with every window minimised would have a bar that cannot be pressed. `bar-press-regions` therefore takes its window from `bar-caption-window` too, which always finds one in a container that holds any. The region says only which bar was pressed. Section 5 says what the press focuses.

Both mean the same by "open". `open-windows`, beside `suppressed-windows`, answers the windows of an item that are neither minimised nor inside a minimised container within it. The item's own mark is on the child that holds it, so it does not count here.

### Shaded floats

A shaded float's bar is placed where its title bar is, and the stored floating box does not change. Unshading therefore returns the window to the same place and size.

| Titles on floats | The shaded bar |
|---|---|
| on | exactly where the title is: above the box, as `tile-under-title` places it |
| off | at the top of the box, as wide as the box |

`show-floating` gives a minimised entry a placement of the bar's tile with a strip request. Three places treat a float as present only when its content is visible, and must take a shaded one too:

- `floating-raise-operations` raises a float's chrome only for a visible placement. Without a change, a shaded bar is never raised and can lie behind a tile.
- `hit-tile` considers visible windows only, so a drag on a shaded bar finds nothing.
- Shadow strips are for visible content and stay so: a shaded float casts none, because a shadow is a decoration of the hidden window.

Stacking uses the owned history before suppressed windows are dropped, as section 2 requires. `plan-inputs` answers it as a fifth value, `stacking`. `evaluate-cell` and `replan` take it after the camera and hand it to `show-floating`. The plan keeps it in a slot of its own, which `bar-caption-window` also reads and `plan-current-p` compares. `front-float` orders floats by this value and not by the filtered history.

### Size proposals

River is sent a size for every placed window, hidden ones included, so that switching tabs never resizes a client (DEC-034). A suppressed window is the exception: it is sent none (DEC-326), apart from a first one, below. Its slot is a strip and no size for the client. The placement says so:

```lisp
(defstruct (placement ...)
  rect visible-p request lines
  suppressed-p)   ; the client is minimised here, or inside a minimised container
```

`arrange-operations` skips these. The client keeps the size it last had, and gets a new one when restored if its slot has changed.

**A window that has no size yet.** River does not start a window until the WM proposes a size for it. Until then the client gets no configure event, does not learn what orrery supports, and cannot be closed. So an adopted window that has never been proposed a size is proposed 0 × 0 once. In river's protocol that means the client chooses its own size. It starts, stays hidden, and gets its slot's size when it is shown or restored (DEC-326).

This happens to a window minimised before its first size, and to one that arrives in a hidden pad or layer, minimised or not. The second kind is not started today until its pad or layer is shown (ISS-048). One rule covers both, and a narrower one would not be safe: river does not tell a restarted orrery whether a window was ever started, so a window saved unstarted could not be told from the others.

A window slot, `proposed-p`, records that a size was sent. `arrange` sets it with every proposal. After the tiers it goes once through the adopted windows that river has not closed, and proposes 0 × 0 to each that still lacks it. A window matched by a restored session starts with it set, since the process before sent one when it adopted the window.

### Zoom

A suppressed window is never the zoom subject, since it is never active. Its zoom marks and its client's requests are kept, so a fullscreen window that is minimised and restored is fullscreen again.

<!-- doctrine:section sec-5 -->
## Focus, restoring and navigation

### The keyboard never stays on a minimised window

Minimising writes the mark, and the filtered history then gives the seat's next open window in that cell, or none. In a pad or the pins, none means that the seat also forgets the cell (`forget-active-cell`), so the keyboard is back in the current context and a window pinned later does not take it. No window is restored to fill the gap. Every seat is covered, because each reads its own history through the same filter. A pending window switch whose candidate is now suppressed stops previewing it (section 2), and minimising also removes it from the switch, through `switch-drop`.

`take-focus`, through which every command and click moves the focus, refuses a suppressed window and changes nothing. `user-focus`, which first ends a pending switch, checks before it does so. So a caller that forgets the rule fails safely. It never restores (DEC-328).

Two places write the focus without it. `enter-context` raises the window that `seat-focus` answers, which is already filtered. `window-arrived` raises a window that has just been placed, and a window placed minimised (section 7) is remembered there instead of focused.

### Restoring

One operation in `src/wm/context.lisp` opens a window or a container, and everything that restores calls it:

```lisp
(defun restore-item (cell item)
  "Clear the minimised mark of ITEM's occurrence in CELL and of each container
above it. Other marks, its siblings' among them, are kept."
  ...)
```

Only the named occurrence changes. The same window minimised in another context stays so.

| Act | Restores | Then focuses |
|---|---|---|
| press a minimised window's bar or tab | the window | the window |
| press a minimised container's bar or tab | the container | its most recent open window, or nothing |
| `focus-window`, and what is built on it | the window and every container above it | the window |
| `restore-last` | the window in the current context, and every container above it there | the window, where it is shown (section 7) |

A container whose windows are each minimised as well opens, and nothing in it takes the focus. Its bars come into view, except in a tabbed container or an accordion where another child has an open window: that child stays in front, since no focus moved. The windows behind it are reached by command.

For a container's bar or tab, the press focuses the most recent of the windows that the cell owns and that are open inside it (`open-windows`, section 4). This changes a press on an open container's bar too: it used to focus the first window in tree order, and a test of SL-029 that said so now expects the last used. When there are none it focuses nothing, and the focus stays where it was. It must not fall back to the window the region names, as `strip-focus-window` does for other bars: a pad or the pins may show that window open, and the press would send the keyboard there. A press on the bar or tab of an open container chooses in the same way among its open windows, and does nothing when it has none. Only when a higher layer covers every open window does it focus the one the region names, as today.

### Focusing a window by name

`focus-window` finds the occurrence as SL-035 (layer visibility) leaves it, and restores as its last step before the focus:

```mermaid
flowchart TD
  start["focus-window WINDOW"] --> find["find its occurrence,<br/>switch context and show<br/>its layer if needed"]
  find --> can{"may it be focused<br/>there?"}
  can -- no --> refuse["refuse; every mark<br/>stays as it was"]
  can -- yes --> restore["restore-item"]
  restore --> focus["user-focus"]
```

`focus-window` reaches the focus by three routes today: a shown cell holds the window, a context in the sequence does, or the hidden pins do. `focus-in-context` is the second. All three end in one helper that calls `restore-item` and then `user-focus`, so none can focus first and restore later.

A window that only a hidden pad holds is refused, and keeps its mark. `restore-item` alone never shows a hidden layer. `focus-window` does, as SL-035 has it: focusing a float by name shows the floats, or the pins, that it is among.

### Moving between windows

Suppressed windows are passed over by next and previous, by the most-recently-used switch, by sibling steps and by directional focus. Each reads the same set:

- `sibling-step` and `neighbour-on` already take the list of windows that may be chosen. Their callers pass the owned windows less the suppressed ones.
- `next-tier-window` and `cell-window` read the owned windows of each tier, and leave out suppressed ones in the same way.
- `focus-in-layer-order`, behind next and previous, takes the neighbour from the layer's owned windows, and leaves out suppressed ones first.
- Directional focus needs one more filter. A folded tile's strip is a candidate already, through `plan-item-rects`, and a folded container's through `folded-container-rects`. Both leave out a bar whose subject is suppressed. An accordion's ordinary folded strips stay candidates, and focusing one opens it as today.

### Windows that arrive

A window that opens, is attached or is moved in lands open. It is placed by the most recent open tile, because the filtered history supplies that tile. An insertion hint whose target has been suppressed since is ignored, so an arrival is never put inside a minimised container by it.

A move into a context that already holds the window minimised opens that occurrence, as an arrival lands open (ISS-054). `move-to-context`, which then only detaches the window from its source, restores the destination's occurrence. So `move-window`, and `toggle-floating` of a pin's or a pad's window, both leave the window open there.

<!-- doctrine:section sec-6 -->
## Clicks, double-clicks and drags on bars

### What each gesture does

| On | Click | Double-click | Drag |
|---|---|---|---|
| an open float's title | focuses | minimises | moves it |
| a shaded float's bar | restores and focuses | ends restored and focused | moves it, still shaded; the focus stays |
| a tile's own title, an accordion's open child included | focuses | minimises | nothing, as today |
| a minimised tile's bar | restores and focuses | the same; the second press is ignored | nothing |
| a minimised container's bar or tab | restores the container, and focuses its most recent open window if it has one | the same; the second press is ignored | nothing |
| a minimised window's tab | restores and focuses | the same | nothing |
| any other tab, or an open container's bar | focuses, as today; nothing when the container has no open window | no special meaning | nothing |

A single click never waits to see whether a second follows (DEC-333).

### Recognition is a pure value

A new file, `src/model/gesture.lisp`, holds the last press on a bar and decides what a press or a release means. It reads no clock: the time is an argument.

```lisp
(defstruct press
  subject      ; the window or container whose bar was pressed
  cell         ; the cell it was pressed in, compared with EQ only
  time         ; milliseconds, monotonic
  shaded-p     ; whether the subject was minimised at this press; a release obeys it
  title-p)     ; whether the bar is the subject's own title, copied from the press region

(defconstant +drag-threshold+ 8)           ; pixels
```

The interval is a variable a user may set, `orrery:*double-click-interval*`, in milliseconds, 300 by default (DEC-344). It is read in `src/wm/seat.lisp` and passed to the pure functions as an argument.

A press is the second of a double-click when it and the press before it are both on the title of the same open subject in the same cell, within the interval, and no drag came between. The pair minimises. After it the stored press is cleared, so a third press starts again.

A click that restores moves the bar from under the pointer, and a tile may now lie there. So for one interval after the restore, presses on any bar are ignored (DEC-344), whether or not the restore moved the focus. The interval counts from the event that restored: the press for a tile, the release for a float, which may have been held for a long time. This also makes a double-click on a minimised window end restored, with no rule of its own. A press on a client's own surface still reaches the client, which is accepted.

River does not say which button pressed a bar, so any button clicks one, as today.

### When each one acts

A tile acts on the press, because nothing else can follow from it. A float acts on the release, because the press may begin a drag:

```mermaid
stateDiagram-v2
  [*] --> Held: press on a float's bar
  Held --> Moving: motion passes the threshold
  Held --> Clicked: release
  Moving --> Idle: release
  Held --> Idle: lost (window closed, lock, switch)
  Clicked --> Idle: shaded: restore and focus
  Clicked --> Idle: open, first click: nothing more
  Clicked --> Idle: open, second click: minimise
  Moving: Moving — box follows the pointer
```

- **Open float.** The press focuses it at once, as today, and takes hold.
- **Shaded float.** The press takes hold without focusing.
- **Held.** No motion is applied until it passes the threshold. From then on the box follows the total motion, and the gesture is a drag, even if the pointer comes back to where it started. River reports the motion once per manage sequence, so a move out and back between two reports is not seen and counts as a click.
- **Lost.** Nothing is restored or minimised. A held press is also lost when its window closes or is opened or minimised by other means before the release, even when its shade is changed and changed back, or its float is replaced by one of the other shade. The release checks this itself, because a close and a release can arrive in one drain, before the closed window is removed. A drag that has begun goes on if only the mark changed.
- **No hold.** Where `grab-site` starts no drag, as under a maximised tile, no release will follow. The float's bar then acts on the press, as a tile's does.

The threshold applies to a drag begun on a float's bar, shaded or open. Without it on an open float, a double-click with a slight tremor would move the window and not minimise it. Drags begun with a modifier key and a button keep moving from the first pixel.

A pointer resize begun on a shaded float's bar starts nothing. Otherwise it would change the hidden box, which shows only in the bar's width (the user's ruling at audit, RV-246 F-6).

A touch that presses a bar while the mouse holds a float takes the place of the mouse's press, and a touch on a float's bar starts a hold that only the mouse ends. This is a known limit, accepted with RSK-012.

### What changes in the code

- The `drag` value gains `past-threshold-p`. `drag-updated` carries it, and once true it stays true. It starts true for every drag not begun on a float's bar.
- `grab-site` does not change for this. It focuses the window under the pointer whether or not a drag follows, and `user-focus` does nothing for a suppressed one (section 5), so a press on a shaded bar takes hold and leaves the focus and any pending switch. SL-037 relies on that focusing too. Its own change to the drag code refuses tiles during a slide and does not touch floats.
- `drag-finish` gives a `:move` that never passed its threshold to the gesture, as a click.
- `press-chrome` reads the occurrence's mark before deciding, since a press region does not say what a press does.
- The seat gains one slot, holding the last press and the time until which presses are ignored. The clock is read in `src/river/river.lisp` when a press or a release arrives, not when the manage sequence acts on it, so a slow sequence does not stretch the interval.

A press is still checked against the display first, as today: its cell must be shown, must hold the window, and must still draw it.

<!-- doctrine:section sec-7 -->
## Requests from clients, and commands

### A client asks to be minimised

River reports `minimize_requested` for a window. There are two cases (DEC-336):

| The window | Result |
|---|---|
| attached | the occurrence in the cell `showing-cell` answers is marked: the pins' or a shown pad's when that holds it, else the current context's. When it answers none, as for a window of another context or a float in a hidden layer, the request is ignored |
| not yet adopted | the window keeps a one-shot flag, `minimize-requested-p`. Its new occurrence is marked as it is inserted, before it can be drawn or focused, and the flag is cleared |

The flag works the same for a window placed by the insertion rules and for one claimed by a pad. A window placed by the rules is remembered in the focus history and not focused. A claimed one gets no history entry, as today. A window matched by a restored session takes its mark from the saved state, and its flag is dropped.

A request from an attached window is acted on in its turn, after the commands queued before it. A request from a window not yet adopted sets the flag at once.

The request is not a lasting preference: nothing minimises the window again after it is restored, and it attaches elsewhere open.

The existing `client-requests` is not reused. It acts on every occurrence of the window and keeps the request.

Each adopted window is told that orrery honours minimising, by adding `:minimize` to its capabilities. This amends DEC-156, which left it out because orrery ignored the request.

### Commands

A new file, `src/commands/minimise.lisp`. No keys are bound in `src` (PRD-003).

| Command | Does |
|---|---|
| `minimise` | marks what the selection covers: the selected container, each item of a run, or the focused window, float or tile |
| `restore-last` | restores and focuses the most recently used suppressed window of the current context |
| `detach-minimised` | detaches every suppressed window of the current context |

**`minimise`** works in whichever cell the keyboard is in, an overlay's included. It refuses the root, which has no slot for a bar, with a message. Minimising a run marks each item by itself and makes no group.

**`restore-last`** works on the current context's occurrence alone. It calls `restore-item` on it, shows the context's floats when it is one (`reveal-float`), and then calls `user-focus`. When the pins or a shown pad also hold the window, the window stays covered here, and the focus goes to it there if it is open there. If it is minimised there too, that mark is kept and the focus does not move. Going through `focus-window` would be wrong: it would restore the other occurrence, leave this one, and choose the same window every time. It reads the stored history of the current context, then takes suppressed windows with no history in tree order. A float in a hidden layer counts. Pressed again, the command restores the next window. This is the way back from under `overlay`, where a minimised window has no bar. With nothing suppressed it does nothing.

**`detach-minimised`** collects `suppressed-windows` of the current context, those in a hidden layer included, and makes one call of `detach-from-context` with the whole list. It leaves out windows that river has closed and orrery has not yet removed (`attachable-p`), since one of them would make the whole call refuse. It ignores the selection, closes no client and restores nothing. A minimised container gives up every window in it, so its grouping is lost. Attachments to other contexts stay. A window attached nowhere else becomes an orphan, which the `orphans` query lists and `attach-window` brings back.

**Floating a selection.** `toggle-floating` on a run that includes minimised members floats the open windows and leaves the minimised ones in the tiles. Otherwise the windows of a minimised group would lose the container that hides them and open, and a lone minimised tile would take its bar's size as its floating size. `toggle-floating-in-context` drops them, so every caller is covered.

There is no toggle. A minimised window never has the focus, so a toggle on the focused window could only ever minimise.

<!-- doctrine:section sec-8 -->
## Restart state, events and queries

### Restart state

The mark is saved in the marks field that every saved child and floating entry already has, container children included. The shapes do not change. The restart format still goes from 6 to 7, because an older orrery refuses a marks list with a key it does not know (DEC-325).

A file of another format starts fresh, by the existing path (DEC-194), and there is no migration framework. The user's live arrangement is kept through the upgrade by a one-off conversion, as was done for SL-035. Since no shape changes, it only has to write 7 for 6 in the header. A file with format 6 cannot hold the new mark. The orrery that writes the file does not yet start windows in hidden pads and layers (section 4), and the new one takes every matched window as started. So the upgrade checks first, from the REPL, that no window of the old process has `window-width` 0, which means that it has reported no size. One that has is shown until it reports one, and the old process is stopped, which saves the file, only when the check passes.

On restore:

- A minimised container that lost some windows keeps its mark. One that collapses into its last child passes the mark on, by the same rule as any other edit.
- The saved focus may name suppressed windows. They stay in the stored history, and the keyboard starts on the most recent open window.

### Events

Two events join the vocabulary:

| Event | Fields | Sent when |
|---|---|---|
| `window_minimised` | `window`, `context` | the window became suppressed in that context |
| `window_restored` | `window`, `context` | it is no longer suppressed there |

They come from comparing `suppressed-windows` of each context in two snapshots, for windows that context holds in both. Minimising a container therefore sends one event for each window in it, and restoring a window inside a container that is still minimised sends none. A window that arrives minimised is described by its opening event. One that leaves the context sends no `window_restored`: `window_detached` or `window_closed` ends its state there, and a move between contexts sends the first of these.

They are sent after the attachment events and before `layout_changed`. The containers' comparison ignores marks, as today, so a minimise sends no `layout_changed`.

### Queries

A window's facts, in events and in the `windows` and `orphans` queries, gain `minimised`: the ids of the contexts in which it is suppressed, in display order. The `tree` query ends the line of each item that carries the mark with `minimised`. A picker can use these to list minimised windows and pass one to `focus-window`.

<!-- doctrine:section sec-9 -->
## Code impact and verification

### Code impact

| Path | Change |
|---|---|
| `src/model/tree.lisp` | `mark-key`; container marks kept by `reitem` and passed on by `normalise-child`; `suppressed-windows`, `open-windows`; `tree-set-marks` for a container too, without normalising |
| `src/model/rule.lisp` | the `:collapses` trait; bar orientation; the placement's `suppressed-p` |
| `src/model/builtin-rules.lisp` | the split with bars; placements in child order; each rule's minimised child; `master-stack-columns`, `with-master`; bar parameters through `:style-params` |
| `src/model/plan.lisp` | open-child fallbacks; the generic fold; shaded floats; the stacking order; the camera's extent from the rule's parameters; no proposals for suppressed windows |
| `src/model/chrome.lisp` | vertical bars; the minimised colour; caption apart from press target; raising shaded floats |
| `src/model/direction.lisp`, `src/model/resize.lisp`, `src/model/drag.lisp` | edits through laid-out columns and `with-master`; nearest open neighbour; space less bars; the extent an edge's fraction is of; the drag threshold |
| `src/model/display.lisp` | suppressed windows passed over. `neighbour-on` needs no change, since its callers pass the eligible windows (section 5) |
| `src/model/lists.lisp` | two list helpers, `items-without` and `insert-nth` |
| `src/model/gesture.lisp` | new: presses, double-clicks |
| `src/model/style.lisp` | `:bar-minimised` |
| `src/model/restart-state.lisp`, `src/model/events.lisp` | format 7; two events and the `minimised` fact |
| `src/wm/seat.lisp`, `src/wm/drag.lisp` | the history filter; `take-focus` refuses; presses on minimised bars; click on release |
| `src/wm/cell.lisp` | the stacking order, from `plan-inputs` to the plan |
| `src/wm/context.lisp`, `src/wm/wm.lisp`, `src/wm/claims.lisp`, `src/wm/restore.lisp` | `restore-item`; marks dropped on arrival; `proposed-p`; the early request; capabilities |
| `src/wm/paint.lisp`, `src/wm/chrome.lisp`, `src/foreign/cairo.lisp` | the turn |
| `src/river/river.lisp` | `minimize_requested`; the time of a press and of a release |
| `src/commands/minimise.lisp` | new: the three commands |
| `src/commands/commands.lisp`, `src/commands/queries.lisp` | open windows for navigation; `focus-window` restores; query fields |
| `src/commands/tiers.lisp` | a suppressed tile that must float before it goes to an overlay is refused, since a minimised window is not floated (section 7) |
| `scripts/perturb-defaults.lisp` | the run with changed defaults sets `:bar-minimised` and `*double-click-interval*` (POL-002) |
| `src/packages.lisp`, `orrery.asd` | exports and the two new files |

This slice is built on the finished code of SL-035 (layer visibility), and on SL-037 (scrolling that slides) if that lands first, as expected.

### Key tests

Most are pure, over literal trees with their own styles (STD-001, STD-002). Layout cases are properties where a property says more than an example.

Layout:

- For every sharing rule, the placements are in child order and cover the rect exactly while any child is open, and each minimised child takes the bar's extent.
- With every child minimised, the bars lie at the start of the rect, and an accordion shows strips only.
- More bars than fit still leave every open child some space.
- Minimise then restore gives the same tree and the same plan.
- Master-stack gives each of the layouts drawn in section 3, and each child gets its own placement when a bar stands before the master.
- A window entering a master-stack lands in the column it was sent to, or becomes the master, for each count of bars before the master.
- The last open window that leaves the master's group becomes the master when the group collapses into a bar, sent left or right, and goes to its side when the group remains, or becomes the master where that side has no position.
- A resize or a mirror with a minimised child before the master keeps the same master; a resize also keeps the order. With every child minimised, a step, a resize and a mirror change nothing.
- A moved window passes a bar and never enters a minimised container, under every rule and entry policy.
- A strip's camera reaches a minimised column at its end.
- In a tabbed container, an open window shows in preference to a minimised group, and to a group whose windows are all minimised.
- A resize beside a bar moves the boundary by as much as the pointer moved, for each row of the extent table in section 3.
- A rule from a user's config shows a bar for a minimised child, also one it would have hidden.
- Minimising a window leaves a one-child container elsewhere in the tree as it was.

Focus:

- No suppressed window is the focus, the active child, the zoom subject, a switch's candidate or a summoned pad's target, for any history.
- A minimised container stays minimised through an edit inside it.
- `focus-window` opens the window and its containers, and leaves its siblings and other contexts alone.
- A refused focus changes no mark.
- In a tabbed container, a press on the tab of a minimised group opens the group and focuses its most recent open window. A press on the tab of an open group with no open window changes nothing, even when a pad shows one of its windows open.
- With everything minimised there is no focus, and a press on the bar or tab of any minimised child opens it, a container's whose windows are all minimised included. That press moves no focus, even when a pad shows one of the windows open.
- Next and previous pass a minimised window.
- Minimising the last open window of a pad or the pins returns the keyboard, and a window pinned later does not take it.

Bars and gestures:

- A turned bar draws the horizontal picture rotated, checked by reading pixels.
- A minimised bar and tab take `:bar-minimised`, and fall back when it is unset. A container's label follows section 4's order.
- Shading keeps the box; a shaded float stays raised above tiles and keeps its place among floats.
- A table of presses, motions and releases with times gives the outcome of each row in section 6.
- A drag that returns to its start is not a click.
- A release does nothing when the window closed or changed shade during the hold, the close and the release in one drain included. Under a maximised tile, a press restores a shaded float at once.
- A press on a shaded bar leaves a pending switch alone.
- After a float held for longer than the interval is released and restored, a press on another bar is ignored until the interval has passed.

Requests and state:

- A request marks the occurrence in view only, and is ignored when there is none, a float in a hidden layer included.
- `minimise` marks a window, each item of a run, or a container, and refuses the root. `restore-last` works through every minimised window in turn, under `overlay`, and when a shown pad holds the window too, whose mark it keeps. `detach-minimised` leaves other contexts' attachments alone, and works when one of the windows has just closed. `toggle-floating` leaves minimised members in the tiles.
- An early request marks the new occurrence before its first size proposal, with and without a claim.
- A minimised client is sent no size, and a hidden tab still is. An adopted window never sent a size is sent 0 × 0, once, whether it is minimised or in a hidden pad or layer. One matched by a restored session is not.
- Moving to another context lands open; attaching leaves the first occurrence minimised.
- After a restart whose saved focus is suppressed, the keyboard is on the most recent open window.
- The mark survives the codec on windows, floats and containers; a format 6 file starts fresh.
- Events and queries report a container's windows one by one.

Two headless tests run against river, for what only river and a real client can show (STD-005). In the first, a real window is minimised, river hides it, a press on its bar is delivered, and the window returns. It waits for the events the WM sends (STD-004). That no size is proposed is left to the pure test of the operations. An early request needs no river test for its order: river announces a window and reports its pending request in one sequence, in that order, so a WM test can send the same two events. That river starts a hidden window from a 0 × 0 proposal is something only river can show, so a second headless test covers it: a window is claimed by a hidden pad, and the test waits for its dimensions and then closes it, with the pad still hidden.

The user checks vertical labels and the gestures on their own screen.

### Left to the build

The design does not settle five behaviours. Each is accepted as built (RV-246 F-7):

- A pad that shows only shaded floats draws no dim.
- An empty group counts as open in `recent-child`.
- `group` towards a bar takes the next open window beyond it.
- A container that refuses a focus says nothing.
- An accordion whose `:strip-height` is 0 draws no bars for its minimised children.

### Done

- Every criterion above has a test, and the human check is recorded.
- The code compiles without warnings (POL-001), and the run with changed defaults is green (POL-002).

### Reconcile owes

- PRD-002's glossary: minimised, shade, fold, shelve, suppressed.
- DEC-156: minimise is now advertised. DEC-154: marks are no longer only zooms. DEC-193 and DEC-194: the new mark, and format 7.
- DEC-034: hidden tabs are still sent sizes; suppressed windows are not. DEC-326: a window never sent a size is sent 0 × 0 once, so that river starts it, in a hidden pad or layer too. ISS-048 is resolved by this.
- DEC-250 names functions that have since been renamed: `bar-activation` is `strip-focus-window`, and `bar-window` is `bar-destination`.
- The specs that cover bars, the plan and the restart state.

