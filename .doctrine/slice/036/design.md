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

It is not a visibility test. A window behind another tab is hidden but not suppressed, and a shaded float is suppressed though its bar is in view.

Membership does not change either. `owned-windows` and `held-windows` still include suppressed windows: the cell owns them, draws their bars, and takes presses on them.

The focus history is filtered at one point. `seat-focus-history` already drops windows the cell does not own. It now drops suppressed ones as well. The plan, the active child of each container, the zoom subject, the camera, the target for an arriving window and the focus fallback all read this list, so they agree without a check of their own. The stored history is left whole, and a restored window takes its old place in it.

Three fallbacks do not come from the history and need the open-child rule stated:

- `recent-child` falls back to the first child. It falls back to the first open child, and answers NIL when there is none.
- `active-leaf` and the bar label accept a container with no active child.
- `active-occurrence` ends with the topmost float. It ends with the topmost open float.

One reader must not lose suppressed windows: `floating-order` stacks floats by history and puts unknown ones at the bottom. With the filtered list, shading a float would drop its bar beneath every other float. The plan therefore also takes the stored order for stacking, and a shaded float keeps its place.

Invariants:

1. No suppressed window is ever a seat's keyboard focus, a container's active content or a zoom subject.
2. Minimising and restoring a window leaves the tree, weights, widths, floating box, zoom marks and stored history as they were.
3. A context in which every window is minimised has no focus, and all its bars can still be pressed.

<!-- doctrine:section sec-3 -->
## How tiles make room

### One split, used by every sharing rule

Today `share` splits a rect along one axis by weight. It becomes a split with two kinds of child (DEC-316): a minimised child takes a fixed extent, and the open ones share what is left by weight, all in child order.

```lisp
(defun bar-extent (params extent count)
  "The extent one minimised child takes of EXTENT shared by COUNT children:
the bar and the room around it, at most an equal share."
  (min (+ (getf params :bar-height 0) (getf params :bar-room 0))
       (/ extent count)))
```

The cap keeps the arithmetic exact and leaves every open child some space, however many bars there are. With every child minimised, the bars lie at the start of the rect and the rest is empty.

A rule receives the bar's size as a parameter and still never reads the style. The existing trait `:style-params` supplies two values to `share-h`, `share-v`, `master-stack` and `run-h`:

- `:bar-height`, the style's bar height. A container's own `:bar-height` parameter wins, as for every style parameter.
- `:bar-room`, the insets a tile has along an axis. A strip fills the inset box of its tile, so the tile must be larger than the bar by this much.

A rule answers for a minimised child with a placement that is a strip request. The evaluator already knows how to turn one into a bar with no visible content.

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

The last row needs no trait. After a rule has answered, the evaluator replaces the placement of any minimised child that is neither hidden nor already a strip. A rule written in the user's config therefore works without change, though it frees no space.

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

- `master-columns` keeps its name and answers the dealt columns. `master-stack-refit`, `with-left-count` and `master-stack-mirror` read it, since they decide what `:left-max` means.
- `master-stack-columns` answers the columns laid out. `master-stack`, the step handler, the edge-move handler and `master-stack-run-edge` read it, since they act on what the user sees.

**The order hazard.** Several edits rebuild the children as `(cons master (append left right))`, which assumes that the master is the first child. With a minimised child before it, a resize would reorder the tree. One helper replaces every such rebuild:

```lisp
(defun with-master (master others index)
  "OTHERS with MASTER inserted at INDEX, or before their first open child when
that comes sooner, so that MASTER is still the first open child."
  ...)
```

INDEX is the master's place before the edit. An edit that only changes weights then leaves the order as it was, and a mirror cannot promote another window to master.

`column-top` counts from the master, not from the first child. A window entering `:first` is open and first, so it becomes the master, as today.

### Resizing beside a bar

An edge next to a minimised child moves the boundary between the nearest open windows on either side. `trade-edge` and `run-move-edge` look for the nearest open sibling instead of the next one, and a minimised child's own edges do not move.

Weights now divide only the space the bars leave. `trade-weight` therefore totals the open children's weights, and `owner-extent`, which turns pointer motion into a fraction, subtracts the bars. Without both, the edge would drift away from the pointer.

### Swapping

A minimised tile keeps its slot. Swap commands and drops can trade with it, and the mark travels with the window. In a master-stack, trading the master for a later bar makes the next open child the master.

The camera work in SL-037 (animated scrolling) also changes `run-h` and the camera step. Whichever slice lands second must take the sum of real widths from `run-extent`.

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

A vertical bar is the horizontal picture, turned. The picture is composed as if the bar were lying down, with width and height exchanged, and the painter turns it once before the existing steps run:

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

A container's bar is labelled with its most recent open window, which is not always what a press focuses (DEC-331). With every window inside minimised there is no open one, and the label falls back to the most recent by the stored order, then to the first in tree order. One function in `src/model/plan.lisp`, `bar-caption-window`, answers this for labels. `strip-focus-window` still answers for presses.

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

Stacking uses the owned history before suppressed windows are dropped, as section 2 requires. The plan keeps that list in a slot of its own, `stacking`, and `plan-current-p` compares it.

### Size proposals

River is sent a size for every placed window, hidden ones included, so that switching tabs never resizes a client (DEC-034). A suppressed window is the exception: it is sent none (DEC-326). Its slot is a strip and no size for the client. The placement says so:

```lisp
(defstruct (placement ...)
  rect visible-p request lines
  suppressed-p)   ; the client is minimised here, or inside a minimised container
```

`arrange-operations` skips these. The client keeps the size it last had, and gets a new one when restored if its slot has changed.

### Zoom

A suppressed window is never the zoom subject, since it is never active. Its zoom marks and its client's requests are kept, so a fullscreen window that is minimised and restored is fullscreen again.

<!-- doctrine:section sec-5 -->
## Focus, restoring and navigation

### The keyboard never stays on a minimised window

Minimising writes the mark and nothing else about focus. The filtered history then gives the seat's next open window in that cell, or none. No window is restored to fill the gap. Every seat is covered, because each reads its own history through the same filter. A pending window switch whose candidate is now suppressed forgets it, through `switch-drop`.

`take-focus`, the lowest function that moves the focus, refuses a suppressed window and changes nothing. So a caller that forgets the rule fails safely. It never restores (DEC-328).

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
| press a minimised window's bar | the window | the window |
| press a minimised container's bar | the container | its most recent open window |
| `focus-window`, and what is built on it | the window and every container above it | the window |
| `restore-last` | as `focus-window` | the window |

A container whose windows are each minimised as well opens with its bars in view, and nothing in it takes the focus.

`strip-focus-window` answers for a container's bar from the owned windows that are open inside it. For that question the container's own mark does not count, since the press is about to clear it.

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

A window that only a hidden pad holds is refused, and keeps its mark. Restoring alone never shows a hidden layer.

### Moving between windows

Suppressed windows are passed over by next and previous, by the most-recently-used switch, by sibling steps and by directional focus. Each reads the same set:

- `sibling-step` and `neighbour-on` already take the list of windows that may be chosen. Their callers pass the owned windows less the suppressed ones.
- `next-tier-window` and `cell-window` read the owned windows of each tier, and leave out suppressed ones in the same way.
- Directional focus needs one more filter. A folded tile's strip is a candidate already, through `plan-item-rects`, and a folded container's through `folded-container-rects`. Both leave out a bar whose subject is suppressed. An accordion's ordinary folded strips stay candidates, and focusing one opens it as today.

### Windows that arrive

A window that opens, is attached or is moved in lands open. It is placed by the most recent open tile, because the filtered history supplies that tile. An insertion hint whose target has been suppressed since is ignored, so an arrival is never put inside a minimised container by it.

<!-- doctrine:section sec-6 -->
## Clicks, double-clicks and drags on bars

### What each gesture does

| On | Click | Double-click | Drag |
|---|---|---|---|
| an open float's title | focuses | minimises | moves it |
| a shaded float's bar | restores and focuses | ends restored and focused | moves it, still shaded; the focus stays |
| a tile's own title, an accordion's open child included | focuses | minimises | nothing, as today |
| a minimised tile's or container's bar | restores and focuses | the same; the second press is ignored | nothing |
| a minimised window's tab | restores and focuses | the same | nothing |
| any other tab or container bar | as today | no special meaning | nothing |

A single click never waits to see whether a second follows (DEC-333).

### Recognition is a pure value

A new file, `src/model/gesture.lisp`, holds the last press on a bar and decides what a press or a release means. It reads no clock: the time is an argument.

```lisp
(defstruct press
  subject      ; the window or container whose bar was pressed
  cell         ; the cell it was pressed in, compared with EQ only
  time         ; milliseconds, monotonic
  shaded-p)    ; whether the subject was minimised at this press

(defconstant +double-click-interval+ 220)  ; milliseconds
(defconstant +drag-threshold+ 8)           ; pixels
```

A press is the second of a double-click when it is on the same subject in the same cell within the interval, and no drag came between. The pair does the opposite of `shaded-p` at its first press:

- The first press was on an open window: the pair minimises.
- The first press was on a minimised one: the first click has already restored, so the pair does nothing more.

After a double-click the stored press is cleared, so a third press starts again.

A click that restores moves the bar from under the pointer, and a tile may now lie there. For the rest of the interval, presses on any bar are therefore ignored (DEC-344). A press on a client's own surface still reaches the client, which is accepted.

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
- **Held.** No motion is applied until it passes the threshold. From then on the box follows the total motion, and the gesture is a drag, even if the pointer comes back to where it started.
- **Lost.** Nothing is restored or minimised.

The threshold applies to a drag begun on a float's bar, shaded or open. Without it on an open float, a double-click with a slight tremor would move the window and not minimise it. Drags begun with a modifier key and a button keep moving from the first pixel.

### What changes in the code

- The `drag` value gains `past-threshold-p`. `drag-updated` carries it, and once true it stays true. It starts true for every drag not begun on a float's bar.
- `grab-site` focuses the window before it starts the drag. The focusing moves out, to its callers, so that a press on a shaded bar can take hold without it.
- `drag-finish` gives a `:move` that never passed its threshold to the gesture, as a click.
- `press-chrome` reads the occurrence's mark before deciding, since a press region does not say what a press does.
- The seat gains one slot for the last press. The clock is read in `src/river/river.lisp` when the press arrives, not when the manage sequence acts on it, so a slow sequence does not stretch the interval.

A press is still checked against the display first, as today: its cell must be shown, must hold the window, and must still draw it.

<!-- doctrine:section sec-7 -->
## Requests from clients, and commands

### A client asks to be minimised

River reports `minimize_requested` for a window. There are two cases (DEC-336):

| The window | Result |
|---|---|
| attached | the occurrence in view is marked: the one in the pinned context or a shown pad when that owns it, else the current context's. With none in view, the request is ignored |
| not yet adopted | the window keeps a one-shot flag, `minimize-requested-p`. Its new occurrence is marked as it is inserted, before it can be drawn or focused, and the flag is cleared |

The flag works the same for a window placed by the insertion rules and for one claimed by a pad. Such a window is remembered in the focus history and not focused. A window matched by a restored session takes its mark from the saved state, and its flag is dropped.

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

**`restore-last`** goes through `focus-window`, so containers above the window open too. It reads the stored history of the current context, then takes suppressed windows with no history in tree order. Pressed again, it restores the next one. This is the way back from under `overlay`, where a minimised window has no bar. With nothing suppressed it does nothing.

**`detach-minimised`** collects `suppressed-windows` of the current context and makes one call of `detach-from-context` with the whole list. It ignores the selection, closes no client and restores nothing. A minimised container gives up every window in it, so its grouping is lost. Attachments to other contexts stay. A window attached nowhere else becomes an orphan, which the `orphans` query lists and `attach-window` brings back.

There is no toggle. A minimised window never has the focus, so a toggle on the focused window could only ever minimise.

<!-- doctrine:section sec-8 -->
## Restart state, events and queries

### Restart state

The mark is saved in the marks field that every saved child and floating entry already has, container children included. The shapes do not change. The restart format still goes from 6 to 7, because an older orrery refuses a marks list with a key it does not know (DEC-325).

A file of another format starts fresh, by the existing path (DEC-194), and there is no migration framework. The user's live arrangement is kept through the upgrade by a one-off conversion, as was done for SL-035. Since no shape changes, it only has to write 7 for 6 in the header. A file with format 6 cannot hold the new mark.

On restore:

- A minimised container that lost some windows keeps its mark. One that collapses into its last child passes the mark on, by the same rule as any other edit.
- The saved focus may name suppressed windows. They stay in the stored history, and the keyboard starts on the most recent open window.

### Events

Two events join the vocabulary:

| Event | Fields | Sent when |
|---|---|---|
| `window_minimised` | `window`, `context` | the window became suppressed in that context |
| `window_restored` | `window`, `context` | it is no longer suppressed there |

They come from comparing `suppressed-windows` of each context in two snapshots, for windows that context holds in both. Minimising a container therefore sends one event for each window in it, and restoring a window inside a container that is still minimised sends none. A window that arrives minimised is described by its opening event, and one that is detached by `window_detached`.

They are sent after the attachment events and before `layout_changed`. The containers' comparison ignores marks, as today, so a minimise sends no `layout_changed`.

### Queries

A window's facts, in events and in the `windows` and `orphans` queries, gain `minimised`: the ids of the contexts in which it is suppressed, in display order. The `tree` query ends the line of each item that carries the mark with `minimised`. A picker can use these to list minimised windows and pass one to `focus-window`.

<!-- doctrine:section sec-9 -->
## Code impact and verification

### Code impact

| Path | Change |
|---|---|
| `src/model/tree.lisp` | `mark-key`; container marks kept by `reitem` and passed on by `normalise-child`; `suppressed-windows`; `with-item-mark` for a window or container |
| `src/model/rule.lisp` | bar orientation; the placement's `suppressed-p` |
| `src/model/builtin-rules.lisp` | the split with bars; each rule's minimised child; `master-stack-columns`, `with-master`; bar parameters through `:style-params` |
| `src/model/plan.lisp` | open-child fallbacks; the generic fold; shaded floats; the stacking order; no proposals for suppressed windows |
| `src/model/chrome.lisp` | vertical bars; the minimised colour; caption apart from press target; raising shaded floats |
| `src/model/direction.lisp`, `src/model/resize.lisp`, `src/model/drag.lisp` | edits through laid-out columns and `with-master`; nearest open neighbour; space less bars; the drag threshold |
| `src/model/neighbour.lisp`, `src/model/display.lisp` | suppressed windows passed over |
| `src/model/gesture.lisp` | new: presses, double-clicks |
| `src/model/style.lisp` | `:bar-minimised` |
| `src/model/restart-state.lisp`, `src/model/events.lisp` | format 7; two events and the `minimised` fact |
| `src/wm/seat.lisp`, `src/wm/drag.lisp` | the history filter; `take-focus` refuses; presses on minimised bars; click on release |
| `src/wm/context.lisp`, `src/wm/wm.lisp`, `src/wm/claims.lisp`, `src/wm/restore.lisp` | `restore-item`; marks dropped on arrival; the early request; capabilities |
| `src/wm/paint.lisp`, `src/foreign/cairo.lisp` | the turn |
| `src/river/river.lisp` | `minimize_requested`; the time of a press |
| `src/commands/minimise.lisp` | new: the three commands |
| `src/commands/commands.lisp`, `src/commands/queries.lisp` | open windows for navigation; `focus-window` restores; query fields |
| `src/packages.lisp`, `orrery.asd` | exports and the two new files |

SL-035 (layer visibility) is still changing `context.lisp`, `seat.lisp` and `focus-window`. This slice is built on its finished code.

### Key tests

Most are pure, over literal trees with their own styles (STD-001, STD-002). Layout cases are properties where a property says more than an example.

Layout:

- For every sharing rule, the placements cover the rect exactly while any child is open, and each minimised child is as thick as the bar.
- More bars than fit still leave every open child some space.
- Minimise then restore gives the same tree and the same plan.
- Master-stack gives each of the layouts drawn in section 3.
- A resize, a step or a mirror with a minimised child before the master keeps the same master; a resize also keeps the order.
- A resize beside a bar moves the boundary by as much as the pointer moved.
- A rule from a user's config shows a bar for a minimised child.

Focus:

- No suppressed window is the focus, the active child or the zoom subject, for any history.
- A minimised container stays minimised through an edit inside it.
- `focus-window` opens the window and its containers, and leaves its siblings and other contexts alone.
- A refused focus changes no mark.
- With everything minimised there is no focus, and a press on a bar restores.

Bars and gestures:

- A turned bar draws the horizontal picture rotated, checked by reading pixels.
- Shading keeps the box; a shaded float stays raised above tiles and keeps its place among floats.
- A table of presses, motions and releases with times gives the outcome of each row in section 6.
- A drag that returns to its start is not a click.

Requests and state:

- An early request marks the new occurrence before its first size proposal, with and without a claim.
- A minimised client is sent no size, and a hidden tab still is.
- Moving to another context lands open; attaching leaves the first occurrence minimised.
- The mark survives the codec on windows, floats and containers; a format 6 file starts fresh.
- Events and queries report a container's windows one by one.

One headless test against river minimises a real window, sees its bar and no configure, presses the bar, and sees the window return. The user checks vertical labels and the gestures on their own screen.

### Done

- Every criterion above has a test, and the human check is recorded.
- The code compiles without warnings (POL-001), and the run with changed defaults is green (POL-002).

### Reconcile owes

- PRD-002's glossary: minimised, shade, fold, shelve, suppressed.
- DEC-156: minimise is now advertised. DEC-154: marks are no longer only zooms. DEC-193 and DEC-194: the new mark, and format 7.
- DEC-034: hidden tabs are still sent sizes; suppressed windows are not.
- DEC-250 names functions that have since been renamed: `bar-activation` is `strip-focus-window`, and `bar-window` is `bar-destination`.
- The specs that cover bars, the plan and the restart state.

