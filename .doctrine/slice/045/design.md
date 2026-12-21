<!-- doctrine:section sec-1 -->
## What changes, and the whole-float move

A floating container — windows grouped under one rule, floating in one box —
can now move to another context as one: by `move-to-context`,
`carry-to-context`, their next/previous forms, `unpin`, `pin` and
`send-to-pad`. A tiled run or container sent to a pin or a pad floats as one
container first, then moves the same way, so a pad can hold a group. Today
both are refused ("a floating container cannot change context yet") and a pad
takes one window at a time.

The boundary: one new membership primitive in `src/wm/membership.lisp` does
the move; the commands in `src/commands/` choose what to move and report it;
the model (`src/model/`) gains nothing new. No restore-format change: format 9
already stores a container in a floating entry (SPEC-004, DEC-353).

```mermaid
flowchart LR
  subgraph commands [src/commands]
    MI[move-items] --> MF
    SO[send-to-overlay] --> TF[toggle-floating-in-context]
    SO --> MF
    CP[carry-to-pad] --> SO
    CP --> SP[summon-pad + target]
  end
  subgraph wm [src/wm/membership.lisp]
    MW[move-window-to-context] -- float case --> MF[move-float-to-context]
    MW -- tile, window of a group --> MW
  end
```

Every route that moves a whole float ends in `move-float-to-context`. The
one-window move keeps its tile case and its "window inside a floating
container" case (DEC-351: that window leaves its group as a plain float, or
tiles), and hands its plain-float case over.

### `move-float-to-context` (DEC-394)

```lisp
(defun move-float-to-context (wm seat item destination source)
  "Move ITEM, a whole float of SOURCE's cell (a window floating alone or a
floating container), to DESTINATION whole: its layout, its marks and its box.
It arrives open (OPENED-CHILD, DEC-326) and floating, whatever DESTINATION
draws (DEC-396). Answers :MOVED, :DETACHED, :UNCHANGED or NIL (DEC-269), and
after :MOVED, second, the item of the float that arrived, as DESTINATION's cell
stores it."
  ...)
```

**Current behaviour.** `move-window-to-context` moves a plain float whole:
it takes the entry's box, adds `(fresh-child (opened-child …))` to the
destination's floating list, calls `window-arrived`, then detaches the window
from the source. `move-items-to-context` handles tiled items only and refuses
a destination that draws no tiles.

**Target behaviour.** The same steps, generic over the entry's item:

| step | what happens | outcome |
|---|---|---|
| 0 | DESTINATION or SOURCE is not a context of WM (`check-context-member`, both, first) | signals; neither cell is read or written |
| 1 | DESTINATION is SOURCE | `:unchanged`; no further check runs (DEC-104, DEC-266) |
| 2 | ITEM is not a whole float of SOURCE's cell (`floating-entry`) | refuse, NIL |
| 3 | a window of ITEM is not attachable (`check-attachable`) | NIL, nothing changes |
| 4 | split ITEM's windows: HELD, those DESTINATION's cell holds; ARRIVING, the rest | — |
| 5 | ARRIVING is empty | `detach-held` (below); `:detached` |
| 6 | otherwise | read the arrivals' order in SOURCE; add the arriving entry to DESTINATION's floating list; append the arrivals to the commanding seat's history in that order (both below); open each HELD occurrence there (DEC-399); then detach every window from SOURCE; `:moved` and the arrived item |

The arriving entry is the source entry, opened, and pruned only when some
window overlaps:

```lisp
(let ((opened (fresh-child (opened-child entry))))
  (if held
      (reitem opened (tree-remove-windows (child-item opened) held))
      opened))
```

Pruning works on the opened item, so no arriving window gets its minimised
mark back. In step 6 HELD is non-empty only for a container, since step 5
takes a plain float that is held; a plain float therefore never reaches
`tree-remove-windows`, which takes a container. `add-floating` stores through
`edit-floating`, which settles the entry (`settled-entry`): a container left
with one window becomes a plain float in the same box (DEC-210).

The second value is a window when the entry settled to one. A container keeps
its id across the move (`stamp-ids` gives one only where it is missing).

**Nothing arrives.** Step 5 is a function of its own. `move-window-to-context`
uses it for its `:detached` case, and a send uses it for tiled items, which
need not float first (§ Sending a selection):

```lisp
(defun detach-held (wm windows destination source)
  "Detach WINDOWS, all of which DESTINATION holds, from SOURCE in one pass, and
open each in DESTINATION (RESTORE-ITEM, DEC-399). Runs in WITH-PAD-DEPARTURES
itself, so a caller adds none. Answers :DETACHED."
  ...)
```

**Arrivals in history.** Membership records a group's arrivals without
taking focus, as the tiled path does (`move-items-to-context`). Both paths
share two helpers extracted from that function:

```lisp
(defun departure-order (wm seat cell windows)
  "WINDOWS, which are about to leave CELL, most recently used by SEAT there
first (SEAT-OWNED-HISTORY), the rest after them in their own order."
  (recent-first windows (seat-owned-history seat cell wm)))

(defun remember-windows (seat cell windows)
  "Append WINDOWS to SEAT's history in CELL, in order. Nothing without SEAT."
  ...)
```

The order of these steps matters:

1. `departure-order` reads SOURCE before either cell is written. A shown pad
   owns a window as soon as its cell holds it, and `seat-owned-history` would
   then leave that window out of SOURCE's history.
2. The entry is stored in DESTINATION.
3. `remember-windows` appends the arrivals there, for the commanding seat only.
4. The detach drops every seat's occurrences in SOURCE (DEC-216).

Use in a third context does not reorder the arrivals.

Focus stays with the commands for a group (§ carry, § the send path). The
one-window move keeps its current contract: a plain float arriving in the
current context takes the commanding seat's focus, as `window-arrived` gives
it today. `move-float-to-context` keeps that rule for a whole float that is
one window, and only for it:

```lisp
(when (and seat (not (container-p item)) (eq destination (current-context wm)))
  (setf (seat-focus seat destination-cell) item))
```

The box is carried unchanged: it is stored as fractions of the padded area and scaled and
clamped when placed (DEC-184, DEC-185, DEC-192), and a context has one cell
(DEC-093), so there is no destination output to choose (inq-7; IMP-004 owns
per-output cells).

Invariants:

- Attach before detach (DEC-187): the arrival is stored before SOURCE loses
  anything, so no window is in no context midway.
- Only the commanding SEAT's history gains the arrivals, in source-cell
  order (`departure-order`); every seat loses its SOURCE occurrences in one
  pass (`detach-from-context`), after the arrivals are recorded (DEC-216).
- Both contexts are checked as WM's before any branch reads a cell, captures
  departures or writes; a foreign context signals and changes nothing.
- DESTINATION's cell never holds a window twice (ADR-005): HELD windows stay
  in their own place there, with their own layer and zoom marks. The
  only marks the move clears there are the minimised marks of HELD windows and
  of the containers above them (DEC-210, DEC-399).
- A pad at either end makes this a pad operation: departures are captured
  before and settled after `:moved` or `:detached`, never after `:unchanged`
  or a refusal (DEC-284).

### The one-window move hands over

`move-window-to-context` keeps its contract, docstring outcomes included. It
runs both `check-context-member` checks first, as today, then delegates when
WINDOW is a plain float of SOURCE:

```lisp
(if (floating-entry (cell-floating (context-cell source)) window)
    (move-float-to-context wm seat window destination source)
    …the tile and window-of-a-group cases, as today…)
```

It keeps no plain-float case of its own, and its `:detached` branch calls
`detach-held`. The pad rule becomes one macro over the existing
`with-departures`:

```lisp
(defmacro with-pad-departures ((wm destination source) &body body)
  "Run BODY, which writes a move from SOURCE to DESTINATION, inside
WITH-DEPARTURES when either is a pad (DEC-284). Answers BODY's values."
  ...)
```

The cases it keeps answer the window as a second value after `:moved`, so every
arrival names what arrived; the first value does not change.

Every check and refusal comes before the macro, the box check for a window of a
group included (`leaving-box`, § Sending a selection), so it wraps only writes.
There are three places, each with its own use of the macro: the body of
`detach-held`, step 6, and the two arrivals that `move-window-to-context` keeps.
None of these calls another, so departures settle once per move. The commands
that call `detach-held` directly (`send-to-overlay`, `move-floating-items`) need
no wrapper of their own.

`move-items-to-context` (tiled items) behaves as today. Its overlap rule keeps the
destination's minimised marks (DEC-210); the difference from whole-float
moves is ISS-061, outside this slice.

<!-- doctrine:section sec-2 -->
## When the destination already holds some of the windows

A window can be in several contexts, but a cell holds it at most once
(ADR-005). So a floating container can arrive where some of its windows
already are. The destination's own occurrences win: each stays where it is
there, the rest arrive as the group, and every window leaves the source
(DEC-210). This section gives the results of steps 4–6 of
`move-float-to-context`; it adds no mechanism.

Let the source float `G` in box `B`:

| `G` | the destination holds | the destination gains | outcome |
|---|---|---|---|
| `(share-h () a b c)` | nothing | `(share-h () a b c)` in `B` | `:moved` |
| `(share-h () a b c)` | `b`, tiled | `(share-h () a c)` in `B` | `:moved` |
| `(share-h () a b c)` | `b` and `c` | plain float `a` in `B` | `:moved` |
| `(share-h () a (share-v () b c))` | `b` | `(share-h () a c)` in `B` | `:moved` |
| `(share-h () a (tabbed () b c))` | `b` | `(share-h () a (tabbed () c))` in `B` | `:moved` |
| `(share-h () a (tabbed () b))` | `a` | plain float `b` in `B` | `:moved` |
| `(share-h () a b c)` | `a`, `b` and `c` | nothing; no box is used | `:detached` |
| plain float `a` | `a` | nothing, as today | `:detached` |

In every row the source loses the whole of `G`: `edit-floating` settles each
entry it stores and drops one with no window left.

What happens to each part:

- **A held window** keeps its place in the destination, tiled or floating,
  alone or in another group, and keeps its zoom marks. It opens, and so does
  each container that hides it there (`restore-item`, DEC-399). It gains no
  history entry from the move. Opening a container can also bring a sibling
  into view: one that only that container hid. The sibling's own marks and
  history do not change, so one minimised itself stays minimised.
- **An arriving window** keeps its zoom marks and its order among the windows
  that remain. It arrives open, whatever was minimised in the
  source (DEC-326).
- **The group** keeps its rule, parameters and box. Items that keep their
  place in it keep their weights.
- **A nested container left with one child**, in a group that keeps two windows
  or more, collapses only when its rule is transparent, such as `share-h` (`normalise`). The child then takes the
  container's place, with that place's weight. A `tabbed` one stays, with one
  tab.
- **A group left with one window** in all becomes a plain float in the group's
  box, whatever its rules and however deep the window sat (`settled-entry`).

"Holds" means the destination's own cell (`cell-holds-window-p`). A window
the destination only shows through an embed is not held: it arrives with the
group.

A tiled container or run moved by `move-items-to-context` follows the same
partition but leaves held occurrences minimised. That difference is ISS-061
and does not change here.

<!-- doctrine:section sec-3 -->
## Sending a selection to a pin or a pad

`pin`, `send-to-pad` and `carry-to-pad` send the selection into an overlay
through one function, `send-to-overlay` (`src/commands/tiers.lisp`). An
overlay draws floats only (DEC-257), so what arrives is always one float
(DEC-393). Today the function and its check take one window; now they take
ITEMS, the selected siblings, and SOURCE, the context that holds them.

Everything is checked before anything moves (DEC-397). What is checked depends
on whether some window will arrive:

```mermaid
flowchart TD
  A{"every window attachable?"} -- no --> R["refuse, nothing changes"]
  A -- yes --> S{"overlay is the source?"}
  S -- yes --> U[":unchanged"]
  S -- no --> H{"overlay holds every window?"}
  H -- yes --> D["detach-held (:detached)"]
  H -- no --> C{"can arrive as one float: see the table"}
  C -- no --> R
  C -- yes --> M["float in the source if tiled, then move (:moved)"]
```

| the selection | can arrive as one float when |
|---|---|
| tiled | no item holds an embed, none is wholly minimised, and `lift-box` gives a box |
| one window inside a floating container | `leaving-box` (below) gives a box |
| a whole float | always: it has its box |
| any other part of a floating container | never (DEC-394) |

When the overlay already holds every window, nothing has to arrive, so the
source only drops them, whatever their shape. That includes part of a floating
container: the rest of it stays, settled. Tiled items that hold an embed leave
it behind in the source, as a move to a context does.

### The functions

```lisp
(defun send-float-first-p (items source overlay)
  "True when sending ITEMS must float them in SOURCE first: they tile there, and
OVERLAY, NIL being a pad not yet made, is another context that lacks some
window of theirs."
  ...)

(defun check-sendable (items source overlay)
  "True when ITEMS can go into OVERLAY whole; otherwise refuse, return NIL."
  ...)

(defun send-to-overlay (items source overlay)
  "Send ITEMS into OVERLAY as one float. The outcome and what arrived, as
MOVE-FLOAT-TO-CONTEXT answers; NIL after a refusal."
  ...)
```

After its check `send-to-overlay` has four cases, in this order:

1. The overlay is the source: `:unchanged`. It holds every window, so this
   comes before case 2.
2. The overlay holds every window: `detach-held`, tiled or floating alike.
3. One window: float it when it tiles, then `move-window-to-context`. One
   window of a floating container still leaves its group (DEC-351).
4. Anything else: float the items when they tile
   (`toggle-floating-in-context`), then `move-float-to-context` with the item of
   the entry that holds their first window (`holding-entry`). The toggle
   answers only T, so the entry is found again this way.

One window that leaves a floating container for an overlay floats in the box it
occupies there. `move-window-to-context` works that box out and refuses without
one. The check must ask the same question first, or a send to a new name would
make the pad and then refuse. Both call one function, extracted from the move:

```lisp
(defun leaving-box (wm cell window)
  "The box WINDOW, inside a floating container of CELL, takes as a plain float
elsewhere: the one it occupies in a fresh plan, or NIL (PLACEMENT-TILE-BOX)."
  (placement-tile-box (fresh-plan wm cell) window))
```

`sendable-box` gives `check-sendable` the box of one window: a plain float's own,
`lift-box`'s for a tile, `leaving-box`'s for a window of a floating container. For
tiled items the box is the one `lift-box` gives. The rule of a new container
is the one `toggle-floating` gives (DEC-347, DEC-350).

`send-to-pad` still calls `check-sendable` before `ensure-pad`, with OVERLAY
NIL when the pad does not exist, so a refusal makes no pad.

### A whole float

A selection is a whole floating container when it is the container itself or a
run of two or more that is all its children. One item stands for itself, as
everywhere (`run-unit`): a container that is a float's only child is part of that
float. One predicate says so, for the sends here and the
moves in § The commands:

```lisp
(defun whole-float-of (cell items)
  "The item of CELL's float that ITEMS, siblings, are the whole of, or NIL."
  (when-let ((entry (holding-entry (cell-floating cell) (first items))))
    (let ((item (child-item entry)))
      (and (eq item (run-unit item items)) item))))
```

`run-unit` exists in `src/model/selection.lisp`; the model package now exports
it.

### Refusals

Each refuses the whole selection and changes nothing.

| cause | message |
|---|---|
| a window cannot be attached | `window W cannot be sent now; nothing moved.` (as today) |
| one window, tiled or in a floating container, that is minimised or has no box | `window W could not be floated; nothing moved.` (as today) |
| a tiled item holds an embed | `a float shows no embed; nothing moved.` |
| a tiled item is wholly minimised | `a minimised item cannot float; nothing moved.` |
| no box for a run or a container | `the selection could not be floated; nothing moved.` |
| part of a floating container, more than one window or a nested container | `only a whole floating container, or one window of it, can change context; nothing moved.` |

Only the first applies when the overlay already holds every window.

A minimised item is refused because `toggle-floating-in-context` passes over
it and would leave it behind. A container with some windows open is sent, and
its minimised windows open on arrival (DEC-326).

A cell's root is never among ITEMS (`movable-run`), so selecting a whole
context sends nothing, silently, as for a move. A run of all the root's
children is not the root and is sent.

### What the user is told

`warn-move-outcome` names the one float that moved. It takes the windows sent
and what arrived, `move-float-to-context`'s second value:

| outcome | message, for `send-to-pad` |
|---|---|
| one window arrived | `send-to-pad: moved window W into pad "notes".` |
| a container arrived | `send-to-pad: moved container C (3 windows) into pad "notes".` |
| the pad held the one window | `send-to-pad: pad "notes" already held window W; only detached it.` |
| the pad held them all | `send-to-pad: pad "notes" already held the 3 windows; only detached them.` |

The count is of the windows that arrived. After a partial overlap it is
smaller than the selection. `unpin` uses the same helper; `pin` stays silent
on success, as today.

### In an embed

SOURCE is the embed's home, as for one window today. A run or a container
selected in an embed floats in the home's cell and leaves from there; the host
keeps its embed. This needs no special case: `move-to-context` takes a wider
selection from an embed the same way. Two consequences, both as today:

- The box is lifted from the home's own plan, not from the smaller place the embed gives it in the host.
- A selected container goes whole, with any window the host holds itself and so
  does not show in the embed.

A whole embed selected is its home's root, which sends nothing.

<!-- doctrine:section sec-4 -->
## Carry: move, follow, stay selected

A carry moves the selection and the user follows it. The focus stays on the
window that had it, and a moved container stays selected (DEC-214, DEC-395).
Two things are new: the container may arrive floating, and the destination may
be a pad.

### To a context of the sequence

`carry-items` keeps its steps: note the focused window, `move-items`, then
`focus-in-context`, which switches, shows the destination's floats when the
window is one, and focuses it. Nothing follows when the move was refused.

The last step, `select-arrived`, today reads only the destination's tiles. It
now reads whichever tree holds the focused window there:

| the focused window arrived | the selection becomes |
|---|---|
| in the tiles | as today (`arrived-selection`) |
| in a floating container, all of whose windows just arrived | that container (`moved-container-selection`) |
| in any other float | none |

The third row covers an overlap. When the destination already held the focused
window, it may sit there in a different group, which the user did not move. The
test "all of whose windows arrived" keeps that group from being outlined.
`move-items` therefore answers the windows that arrived for a floating
container too, as it does for tiled items.

`select-arrived` keeps its first argument, a list of the windows that arrived.
What a move or a send answers second is one item, so `move-items` and
`carry-to-pad` pass on its `item-windows` after `:moved`, and an empty list after
`:detached`.

**When a pin or a pad covers the arrival.** The pins and the shown pad are drawn
above the current context, and a window shown twice belongs to the topmost
(`showing-cell`). So when a shown overlay also holds the focused window, the
keyboard goes to that copy, where the user sees the window, as for one window
today. The group still arrives in the destination and its floats are shown. The
keyboard is not on it, so nothing there is outlined: `select-arrived` acts only
when the seat's `keyboard-focus` is in the destination's cell, and otherwise
leaves no selection. A carry to a pad never meets this, because the pad is the
topmost cell.

`carry-to-context` naming a pin or a pad refuses before anything moves:

- a pad: `context "notes" is a pad; carry-to-pad carries there; nothing moved.`
- the pins, which only an id can name: `the pins show in every context; pin
  sends there; nothing moved.`

The check comes after the existing "already there" test, which stays silent, and
before `check-movable` (§ The commands), so for part of a floating container this
message is the one shown.
`move-to-context` has no such check, since it does not switch.

### To a pad

`carry-to-pad NAME` sends, summons the pad and focuses the window that had the
focus:

```mermaid
sequenceDiagram
  participant C as carry-to-pad
  participant S as send path
  participant P as summon-pad
  C->>C: note the focused window
  C->>S: check name and selection, then ensure-pad, then send
  S-->>C: outcome, what arrived
  Note over C: refused or :unchanged: stop
  C->>P: the pad, the seat, the focused window as target
  P->>P: show the pad, settle departures, focus the target, record the summoner
  C->>C: select-arrived in the pad
```

- `send-to-pad` and `carry-to-pad` share the first part, a function that does
  everything `send-to-pad` does today and also answers the pad. They differ in
  the name their messages carry and in what follows.
- The focused window is always one of those sent, because a selection always
  contains the focus. So DEC-395's fallback, the first sent window, never
  arises and needs no code.
- After `:detached` the pad is summoned too: the user asked to go where the
  window is, and it is there.
- After `:unchanged` the selection is in that pad already and the keyboard is on
  it, so nothing happens, as for `carry-to-context`.
- The selection is set after the summon, because taking the focus changes the
  history a selection is tied to (`selection-applies-p`).

It answers the outcome. `show-pad` is unchanged: it still returns to the window
last used in the pad.

### Summoning a pad that holds a group

Today a summon sees only windows that float alone, so a pad holding just a
group would open without the keyboard. Three changes in `src/wm/pads.lisp`
(DEC-398):

```lisp
(defun summonable-p (wm cell window)
  "True when a summon may give the keyboard to WINDOW in CELL, a pad's: CELL
floats it, alone or in a floating container, nothing minimises it, and it is
ATTACHABLE-P."
  (and (holding-entry (cell-floating cell) window)
       (not (member window (cell-suppressed-windows cell) :test #'eq))
       (attachable-p wm window)))
```

- `cell-suppressed-windows` covers the window's own mark and that of every
  container above it, nested ones included.
- `front-float` still walks the entries from the top. From each it takes the
  first summonable window in tree order, so a plain float gives itself.
- `summon-pad` takes a target after its optional WM:
  `(pad seat &optional (wm *wm*) target)`. It focuses TARGET when that is
  summonable, else what `summon-target` finds, and records the summoner from
  the result. One focus request, one record, so a window the pad is waiting for
  still follows the right keyboard (DEC-283).

### Finding a window in a hidden group

`window-place` has the same blind spot: it finds a window in the hidden pins or
a hidden pad only when it floats alone. `focus-window` would refuse a window in
a hidden pinned group, and `raise-or-run` with `show` would start a second copy
of an application that is in a pad's group. Groups become ordinary there with
this slice, so `window-place` asks `holding-entry` in place of `floating-entry`.
A tile of an overlay is still not found.

`raise-through-pads` then has to show the pad with the keyboard on the window it
was asked for. Today it summons, which focuses the window last used there, then
focuses the other one in a second step, and the summoner record names the wrong
window. It now opens the window first and passes it as the target:

```lisp
(restore-item (context-cell place) window)
(summon-pad place seat *wm* window)
```

Opening first keeps a minimised window reachable, since a summon takes only an
open one.

<!-- doctrine:section sec-5 -->
## The commands and the picker

Each command takes the selection: the run, else the outlined container, else
the focused window (`movable-run`). With one window selected each behaves as it
does today.

| command | a whole floating container | a tiled run or container |
|---|---|---|
| `move-to-context`, `move-to-next-context`, `move-to-previous-context` | moves whole; you stay | as today |
| `carry-to-context`, `carry-to-next-context`, `carry-to-previous-context` | moves whole; you follow | as today |
| `pin` | moves whole into the pins, then shows them | floats as one, then the same |
| `unpin` | moves whole into the current context, still floating (DEC-396) | refused: not pinned |
| `send-to-pad NAME` | moves whole into the pad | floats as one, then moves |
| `carry-to-pad NAME` (new) | the same, then shows the pad and follows | the same |

`carry-to-pad` is unbound by default, like the other pad commands.

### Moves between contexts

`move-items` replaces its refusal with a branch for floating items, those that a
float of the source context's cell holds:

```lisp
(defun move-floating-items (items destination source)
  "Move ITEMS, one window of SOURCE or siblings floating there, to DESTINATION.
The outcome and what arrived, as MOVE-FLOAT-TO-CONTEXT answers. The current
context's floats are shown when some went there, and the keyboard follows them
out of an overlay."
  ...)
```

1. The same context: `:unchanged`.
2. Refuse unless `check-movable` (below) allows it.
3. The items are a whole float (`whole-float-of`): `move-float-to-context`.
4. Otherwise DESTINATION holds every window: `detach-held`.

One window goes to `move-window` before these steps. So no caller can detach a
window that the destination lacks: `check-float-shape` allows any one window, and
step 4 would drop it.

Part of a floating container is refused only when something must arrive, for a
move as for a send (DEC-394, DEC-397). A tiled run already works this way
(DEC-210).

**Checking before a context is made.** `run-to-context` resolves a new name by
naming the trailing context, before it reads the selection. A refused move to a
new name would leave a new context behind. So it checks floating items first,
against the context the name already has, or NIL, which holds nothing:

```lisp
(defun check-float-shape (items source destination)
  "True when ITEMS do not float in SOURCE, or are one window or a whole float
there, or DESTINATION, NIL being one not yet made, holds every window of
theirs. Otherwise refuse."
  ...)

(defun check-movable (items source destination)
  "True when DESTINATION is SOURCE, or every window of ITEMS is attachable and
CHECK-FLOAT-SHAPE allows them. Otherwise refuse."
  ...)
```

`run-to-context` calls `check-movable` before `context-named-or-new`. It takes an
optional check of the destination, run before `check-movable`: `carry-to-context`
passes `check-carry-destination`, which refuses a pad and the pins (§ Carry).
`move-floating-items` calls `check-movable` for the callers that name no context.
`check-sendable` uses `check-float-shape` for the last row of its table. A
whole float sent to a new name makes the context, as a tiled selection does.

**Showing the floats.** The whole body runs in `with-overlay-focus`, as in
`move-window`. When DESTINATION is the current context and the outcome is
`:moved` or `:detached`, `reveal-float` is asked for each window of ITEMS until
one answers true, since any of them may be the one that floats there:

| after the move, in the current context | its floats |
|---|---|
| the group arrived | shown |
| nothing arrived; some window already floated there | shown |
| the focused window was tiled there; others arrived as a float | shown; the keyboard is on the tile |
| every window was already tiled there | left as they were |

The keyboard is settled after that, so a group unpinned while the floats are
hidden comes into view with the keyboard on it.

`move-items` answers the windows that arrived, which only a carry reads.

`move-to-context` naming a pad takes a floating container there, as it takes
one float today. A tiled selection is still refused there, since only the sends
float first.

### pin and unpin

- `pin` sends the `movable-run` from `focused-context` to the pins, then shows
  them after any outcome but a refusal.
- `pin-window` stays a function for one window that shows nothing (DEC-393).
- `unpin` calls `move-floating-items` for every selection. `move-window` now passes
  on both values of the move, so that `unpin` can name what arrived. A selection
  wider than one window is refused unless the keyboard's context is the pins:
  `the selection is not pinned; nothing moved.` Both report through
  `warn-move-outcome`.

### The pad commands

```lisp
(defun send-selection-to-pad (name command)
  "Send the selection into the pad NAME, made when there is none, and say what
happened as COMMAND. The outcome, what arrived and the pad; NIL after a refusal,
which makes no pad."
  ...)
```

It takes the place of `send-window-to-pad`. `send-to-pad` answers its outcome;
`carry-to-pad` goes on to summon (§ Carry).

### The picker

The picker already runs orrery's commands for the seat that opened it, so it
gains a command name and loses a special case. In `destinations.luau`:

```lua
if isPad(item) then
  return { { "orrery", carry and "carry-to-pad" or "send-to-pad", item.name } }
end
```

- Both pad rows, an existing pad and "Create pad", take this path. Enter sends,
  Shift+Enter carries.
- `pick.luau`: the hint loses "a pad takes the focused window", and the header
  comment says that a pad takes the selection as one float.
- `contrib/noctalia/README.md`: the `send` row lists `carry-to-pad` in place of
  `show-pad`.

### Documentation

`docs/contexts.md`: the pad and pin text says "selection" where it says
"window", and the command table gains `carry-to-pad`. Its list of commands that leave the tier
hidden says that `pin-window` pins one window. In `docs/keys.md`
the row for `pin` says "selection".

<!-- doctrine:section sec-6 -->
## Test plan

Almost everything here is a change to stored cells and histories, so unit tests
on a WM without a compositor cover it (`make-pad-wm`, `float-tree-wm`,
`pinned-base-wm`, `drawn-host-wm`). River adds no evidence of its own, so no new
river test is planned (STD-005). The picker's panel is checked by hand. Tests supply the pads, style and box they read
(STD-001), and state what the user would see (STD-002).

One existing test is reversed, as the point of the slice:
`a-container-of-a-float-does-not-move-to-another-context` becomes
`a-floating-container-moves-to-another-context-whole`.

### The whole-float move (`t/floating-containers.lisp`)

| behaviour | what the test shows |
|---|---|
| a group moves whole | rule, weights, zoom marks and box unchanged; the source has no float left |
| it arrives open | a window minimised in the source is open |
| overlap | each row of the table in § When the destination already holds some of the windows |
| the destination shows a window only through an embed | it is not held: the whole group arrives |
| an overlap keeps nothing minimised | group a, b with b minimised, a already held: b arrives open |
| a held window opens | so does its container; a sibling minimised itself stays minimised |
| a lone float moves as before | box, marks, outcome and focus, through `move-window-to-context` |
| arrival order | tree order a, b, last used b, a: the destination remembers b, a. Also into the shown pad, and when a third context disagrees |
| a group takes no focus in the move itself | the current context's focus is unchanged by the primitive |
| other seats | their occurrences in the source go; they gain none in the destination |
| a context of another WM | signals; both cells and the histories are unchanged |
| an unattachable window | refused; nothing changes |

**Departures** (DEC-284), with a pad at either end. The seat watched is not the
one that gives the command, so its own focus request cannot hide a fault:

| the other seat | after the move |
|---|---|
| previews a window that leaves the cell it was previewed in, or shows in another | the preview is discarded |
| previews a window the move does not touch | the preview is still pending |
| has its keyboard in a pad whose last window it can focus leaves | its pointer to the pad goes, and the keyboard is in the base |
| any of these, when the move is refused or `:unchanged` | its preview and pointer are as before |

The first row is shown also for a send whose pad holds every window, and for part
of a floating container moved out of a pad to a context that holds it: these
detach without `move-float-to-context`.

### Sends (`t/pads.lisp`, `t/tier-visibility.lisp`, `t/embeds.lisp`)

| behaviour | what the test shows |
|---|---|
| a tiled run, and a container, go to a pad and to the pins | one floating container, in the box `toggle-floating` would give |
| a floating container goes whole | box unchanged |
| each refusal in § Sending a selection | its message; source, sequence and pads unchanged, and no pad made for a new name |
| a tiled container with one window minimised | sent; that window arrives open |
| a cell's root, or a whole embed | nothing moves, nothing is said, and no pad is made |
| a run of all the root's children | sent as one float |
| a window leaving a group with no box | refused before the pad is made |
| the pad holds every window | `:detached`, with no box available: tiled, a whole float, and part of a float, whose rest stays |
| the pad holds some of part of a float | refused |
| a send to the pad it is in | `:unchanged` |
| messages | one window, a container with its count, a partial overlap, and all held; one window leaving a group is named |
| a container selected in an embed | leaves the home as one float; the host keeps its embed |
| a tiled item that holds an embed | refused when it must float; detached, leaving the embed, when all held |

### Moves, unpin and carry (`t/floating-containers.lisp`, `t/tier-visibility.lisp`)

| behaviour | what the test shows |
|---|---|
| move and carry of part of a float | refused; to a new name, no context is made |
| the same, when the destination holds every window | they leave the source, to a sequence context as to a pad |
| a whole float to a new name | the context is made and holds it |
| `move-to-context` naming a hidden pad | a whole float goes there and the pad stays hidden; a tiled run is refused and stays |
| `unpin` of a group | floating, shown with the floats hidden before, the keyboard on it |
| `unpin` with overlaps | each row of the table in § The commands |
| carry of a group | the focus follows, and the group is outlined; a second carry moves it again |
| carry when the focused window was in another group there | that group is not outlined |
| carry from a pad while the shown pins hold the focused window | the pin has the keyboard; the group arrived and is shown; nothing is outlined |
| `carry-to-context` naming a pad or the pins | refused with the message of § Carry, for part of a float too; nothing moves |

### Pads (`t/pads.lisp`, `t/commands.lisp`)

| behaviour | what the test shows |
|---|---|
| `carry-to-pad` | the pad is shown, the focused window has the keyboard though the pad last used another, the group is outlined |
| after `:detached` | the same, without an outline |
| after a refusal | no pad is made or shown |
| a claim pending when it runs | the late window takes the keyboard from the carried one, and from nothing else |
| `show-pad` on a pad with only a group | its first open window has the keyboard; a wholly minimised group gives none |
| `raise-or-run` with `show`, into a hidden group | the requested window, minimised before, is open and has the keyboard; the summoner record names it; nothing is spawned |
| `focus-window` in a hidden pinned group | the pins are shown and it has the keyboard |

### The picker (`contrib/noctalia/picker/test/destinations_test.luau`)

A pad row, existing or new, runs `send-to-pad NAME`, and `carry-to-pad NAME` for
a carry.

That test stops at the command line it builds. The panel itself, its keys and
the seat it acts for need a person (DEC-388). By hand, in the live session, with
a run of several windows selected and the existing pad hidden:

| row | key | look for |
|---|---|---|
| an existing pad | Enter | the pad holds the run as one group; it is not shown; the keyboard stays |
| an existing pad | Shift+Enter | the pad is shown, the group is in it, and the window that had the keyboard still has it |
| "Create pad" | Enter | the pad is made and holds the group; it is not shown |
| "Create pad" | Shift+Enter | the pad is made and shown, with the keyboard on the same window |

The hint under the list no longer says that a pad takes the focused window. The
result goes with the slice's verification evidence.

### Closing evidence

`just gate`, `just integration` and `just perturb` are green on the final tree
(POL-002), with no compiler warning (POL-001).

<!-- doctrine:section sec-7 -->
## Code impact

| path | change |
|---|---|
| `src/wm/membership.lisp` | new `move-float-to-context`, `detach-held`, `leaving-box`, `with-pad-departures`; `departure-order` and `remember-windows` extracted from `move-items-to-context`; `move-window-to-context` hands over its plain-float case |
| `src/wm/departures.lisp` | header comment: `with-pad-departures` is the caller it names |
| `src/wm/pads.lisp` | `summonable-p` and `front-float` see groups; `summon-pad` takes a target |
| `src/commands/commands.lisp` | `whole-float-of`, `check-float-shape`, `check-movable`, `move-floating-items`; changes to `move-window`, `move-items`, `run-to-context`, `carry-to-context`, `carry-items`, `select-arrived`, `window-place`, `raise-through-pads` |
| `src/commands/tiers.lisp` | the send functions take a selection; `pin`, `unpin`, `warn-move-outcome` |
| `src/commands/pads.lisp` | `send-selection-to-pad` in place of `send-window-to-pad`; new `carry-to-pad` |
| `src/packages.lisp` | exports: `run-unit`, `move-float-to-context`, `detach-held`, `leaving-box`, `moved-container-selection`, `carry-to-pad` |
| `contrib/noctalia/picker/lib/destinations.luau`, `contrib/noctalia/picker/pick.luau`, `contrib/noctalia/README.md` | the pad rows, the hint and the documentation |
| `docs/contexts.md`, `docs/keys.md` | sends take a selection; `carry-to-pad` |
| `t/floating-containers.lisp`, `t/pads.lisp`, `t/tier-visibility.lisp`, `t/commands.lisp`, `t/embeds.lisp`, `t/fixtures/wm.lisp`, `contrib/noctalia/picker/test/destinations_test.luau` | the test plan |

`src/model/` changes in no behaviour. The restart format does not change.

Governance changes wait for reconcile, in one revision: DEC-351, DEC-214,
DEC-282, DEC-283 and SPEC-003 (see `notes.md`). ISS-061, minimised windows
already held when a tiled container arrives, stays open.

