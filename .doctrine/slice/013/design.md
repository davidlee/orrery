<!-- doctrine:section sec-01 -->
## Overview

A user can make a window *maximised* or *fullscreen*, and a client can ask for
fullscreen. Both are **zooms**: ways of showing one window larger than its
tile, without moving it in the layout tree.

- **Maximised**: the window fills its cell's layout area. The bar, the outer
  gap and the window's border stay.
- **Fullscreen**: the window fills the whole output. River draws it alone,
  above a top-layer bar, with no border.

Nothing for either zoom exists in `src/` today. This slice implements the
tiled half of REQ-015 (a fullscreen request is honoured; exit restores the
placement). The floating half waits for IMP-053.

The governing ideas:

- A zoom is **remembered and shown while active**. A window shows its zoom
  while it is its cell's *active window*: the window the cell's focus history
  points at. When another window of the cell becomes active, the first window
  returns to its tile and keeps its zoom for later (DEC-135).
- The layout tree keeps its structure. A zoom changes no slot, order or
  weight, so leaving a zoom restores the tiled placement with no extra state
  (ADR-004).
- Rules know nothing of zooms. `evaluate` yields the **rule plan** as today.
  One new pure step, `show-zoom`, turns it into the **shown plan** (DEC-136,
  DEC-145).
- The client is told the truth about what is on screen, and only when it
  changes (DEC-147, DEC-151, DEC-152).

The diagram shows where the new step sits and who reads each plan.

```mermaid
flowchart LR
  Tree["cell tree<br/>(children carry marks)"] --> Evaluate["evaluate"]
  History["focus history"] --> Evaluate
  Evaluate --> RulePlan["rule plan"]
  RulePlan --> ShowMode["show-zoom"]
  Requests["window requests"] --> ShowMode
  OutputRect["output rect"] --> ShowMode
  ShowMode --> ShownPlan["shown plan<br/>(stored on the cell)"]
  RulePlan -->|"fresh-plan"| Commands["commands:<br/>directional focus, move, resize"]
  ShownPlan --> Render["render"]
  ShownPlan --> Chrome["chrome"]
  ShownPlan --> ModeOps["zoom-operations<br/>(client state)"]
```

Commands navigate the rule plan, so a window showing a zoom still has
neighbours (DEC-137). Everything that puts pixels on screen or talks to the
client reads the shown plan. When no zoom is shown, `show-zoom` returns the
rule plan itself, so the common case costs one lookup.

In scope: the marks and their survival through tree edits (`src/model/`), the
shown plan, the client's requests and state (`src/wm/`, `src/river/`), two
toggle commands with default keys, tests.

Not in scope: floating restore (IMP-053); the `fullscreen_requested` output
hint (the window stays on its output); a bar on the overlay layer, which
shows over fullscreen (IDE-019); arbitrary child metadata (IMP-069).

<!-- doctrine:section sec-02 -->
## State: marks, requests and the shown zoom

Three pieces of state, each with one owner (DEC-141, DEC-100).

| state | lives on | values | written by |
|---|---|---|---|
| **marks**: what the user asked for this occurrence | the `child` in the cell's tree | per zoom, `:fullscreen` and `:maximized`: unset, `:on` or `:off` | the toggle commands; `move-to-context`, which carries them; an honoured client request for a zoom, which clears that zoom's marks |
| **request**: what the client asked for | the window struct, two flags: `fullscreen-requested-p`, `maximize-requested-p` | booleans | the four client events |
| **informed zoom**: what orrery last told the client | the window struct, `informed-zoom` | `nil`, `:maximized`, `:fullscreen`, `:fullscreen-lost` | the manage sequence, after it sends a transition; the output-removed event (to `:fullscreen-lost` only) |

An *occurrence* is one window in one cell (ADR-005). A window attached to two
contexts has two children and so two sets of marks, but one request and one
informed zoom. Code spells the values as the protocol does (`:maximized`);
prose stays British (DEC-148).

User marks and client requests have the same shape: one yes-or-no per zoom
(DEC-157). Each zoom is a **dimension**. The mark of a dimension, when set,
overrides the client's flag for that dimension; the two dimensions then
combine as the client's flags do, fullscreen over maximised.

### From state to the shown zoom

Three pure functions in `src/model/` decide what an occurrence shows.

```lisp
;; the zoom type lives in src/model/tree.lisp with the marks (§ Marks):
;; `child` names both, and that file compiles before plan.lisp, where the
;; functions below live
(deftype zoom () '(member :maximized :fullscreen))

(defun requested-zoom (fullscreen-p maximize-p)
  "The zoom two flags ask for: fullscreen over maximised."
  (cond (fullscreen-p :fullscreen) (maximize-p :maximized)))

(defun marked-p (mark requested-p)
  "Whether one dimension is on: true for MARK :on, false for :off, else
REQUESTED-P."
  (ecase mark ((nil) requested-p) (:on t) (:off nil)))

(defun occurrence-zoom (window marks requested-p)
  "The zoom WINDOW shows, with an occurrence's MARKS, while it is active: each
dimension resolved by MARKED-P from its mark and (REQUESTED-P WINDOW zoom),
then combined by REQUESTED-ZOOM."
  (flet ((on-p (zoom)
           (marked-p (getf marks zoom) (funcall requested-p window zoom))))
    (requested-zoom (on-p :fullscreen) (on-p :maximized))))
```

`occurrence-zoom` is "latest act wins" (DEC-142), dimension by dimension
(DEC-157), read together with the two writers:

- A user command sets marks of the focused occurrence (§ Commands). A set
  mark overrides the request for its dimension.
- An honoured client request for a zoom sets or clears that zoom's flag and
  clears that zoom's mark on **every** occurrence of the window. The request
  then governs that dimension everywhere; the other dimension's marks stay.

`:off` exists so that a user can refuse a client's fullscreen in one context:
with the mark merely unset, the request would show again at once (DEC-148).
It refuses one dimension, not every zoom: with fullscreen `:off` and maximise
on, the occurrence shows maximised. It lasts until the client's next request
for that zoom, which clears it: the newer act wins.

Example: the user maximises a browser (maximise `:on`). A video in it asks for
fullscreen: the fullscreen flag is set and the fullscreen marks are cleared,
so the browser shows fullscreen. The video leaves fullscreen: the flag is
cleared, and the browser shows maximised again.

A zoom is shown only while the window is its cell's active window (DEC-135).
That condition is applied in `show-zoom`, not here.

### Which client requests are honoured

Fullscreen requests are always honoured. Maximise requests are honoured only
while `*client-maximize*` is true; it ships `nil` (DEC-150). Clients that
restore a saved maximised state ask for it when they map, and in a tiling
layout each would open covering its cell. While the variable is `nil` the two
maximise events are dropped by their handler: no flag changes and no mark is
cleared.

The request is two flags because the protocol reports two independent states.
A client that is maximised (under the variable), goes fullscreen and leaves it
returns to maximised. The user's marks follow the same shape for the same
reason (DEC-157).

### Consequences worth stating

- **A new window ends the shown zoom.** It takes focus, so it becomes the
  cell's active window, and the marked window returns to its tile. Focusing
  the marked window again shows the zoom again. This follows from DEC-135 and
  is the same rule as any other focus change.
- **A client fullscreen request for a window that is not active is stored,
  not shown.** The client is told it is fullscreen when the window becomes
  active.
- **The switcher's preview counts as focus.** While a switch is pending, the
  plan's active window is the candidate. Stepping away from a zoomed window
  ends its zoom on screen and cancelling restores it; stepping onto a zoomed
  candidate shows it zoomed and tells its client. The preview shows what
  committing gives (DEC-155).
- **Focus on a layer surface** (a launcher, the bar) does not change a cell's
  history, so the shown zoom stays.

<!-- doctrine:section sec-03 -->
## The shown plan

### The plan gains a zoom

```lisp
(defstruct (plan (:copier nil))
  (windows '() :read-only t)
  (containers '() :read-only t)
  (style nil :read-only t)
  (zoom nil :read-only t))   ; (window . zoom), or nil when no zoom is shown
```

A plan with a `zoom` is a shown plan in which that window shows that zoom. A
rule plan always has `zoom` nil.

### `show-zoom`

```lisp
(defun show-zoom (plan requested-p output-rect)
  "PLAN, a rule plan, with the zoom of its active window applied.
REQUESTED-P answers whether a window's client requests a zoom. OUTPUT-RECT is
the whole output. PLAN itself when its active window shows no zoom, or it has
no window.")
```

The steps:

1. Find the plan's **active child**: start at the first container entry (the
   root) and follow each entry's `active` child until it holds a window. This
   is the walk `active-window` in `src/model/chrome.lisp` already does; that
   function moves to `src/model/plan.lisp` and returns the child, so one walk
   serves both. The walk agrees with "the most recent window of the cell's
   history", because `active-child` picks the child that holds the most
   recent window at any depth.
2. Resolve `(occurrence-zoom (child-item child) (child-marks child)
   requested-p)`. When it is nil, return `plan`.
3. Otherwise build a new plan:
   - the active window's placement is visible, with the zoom's rect;
   - every other window placement becomes `(hidden-placement placement)`;
   - every container entry becomes `(hidden-entry entry)`;
   - `zoom` is `(window . zoom)`.

`hidden-placement` and `hidden-entry` return a copy with `visible-p` nil and
every other slot kept. Each is the one place that lists its struct's slots
for a copy, so a slot added later reaches the shown plan without touching
`show-zoom`, as `child-with` does for `child` (DEC-143).

The zoom's rect:

| zoom | rect |
|---|---|
| `:maximized` | `(leaf-placement root-rect t style)`, where `root-rect` is the root container entry's rect |
| `:fullscreen` | `output-rect`, unchanged |

The root entry's rect is the cell's area inset by the style's padding. When
the root has no reserve, a maximised window therefore sits exactly where a
sole tiled window would: inside the padding, with its gap share and its
rings. When the root is tabbed, the entry's rect includes the root's tab-bar
reserve, and the maximised window covers that bar as it covers any other
(DEC-140). No area argument is needed.
`leaf-placement` is the same step every tiled window goes through (DEC-037),
so the rounding rule is shared.

`show-zoom` only reads the active child (research R-3). It never changes
which window is active, so the plan cannot oscillate.

This signature differs from DEC-145's sketch in two ways, both forced by the
decisions that followed it. The zoom is resolved inside, from the active
child's marks and the `requested-p` lookup, because the caller would otherwise
walk to the active child a second time. The usable area is read from the
root entry.

### Why hidden, not removed

Render hides each window whose placement is hidden and each live window the
plan does not mention (DEC-094). Keeping the other windows as hidden entries
means `arrange-operations` still proposes their tiled sizes, so they are the
right size the moment the zoom ends. Hidden container entries draw no tab bar
and no selection outline (see § Chrome), and a maximised window therefore
covers its container's tab bar (DEC-140).

### Storing it

```mermaid
flowchart TB
  Inputs["plan-inputs: area, history, style"] --> EvalCell["evaluate-cell (unchanged)"]
  EvalCell -->|"rule plan"| Fresh["fresh-plan: returned, not stored"]
  EvalCell -->|"rule plan"| Replan["replan"]
  ModeInputs["zoom-inputs: requested-p lookup, output rect"] --> Replan
  Replan -->|"show-zoom"| CellPlan["cell-plan: the shown plan"]
```

- `replan` takes the two extra inputs together, as one keyword argument
  `:zoom`: a `zoom-inputs` struct with two read-only slots, `requested-p` and
  `output-rect`, so neither can be passed without the other. It stores
  `(show-zoom rule-plan requested-p output-rect)`, or the rule plan when
  `:zoom` is nil, the default. It stays one of the two writers of the stored
  plan. Its existing callers in `t/` (`t/cell.lisp`,
  `t/chrome-applier.lisp`, `t/fixtures/wm.lisp`) pass no `:zoom` and are
  unchanged.
- `wm-zoom-inputs` in `src/wm/wm.lisp` chooses them, as `wm-area` and
  `plan-inputs` choose
  the others: a function of a window and a zoom that reads the window's flag
  for that zoom, and the laid-out output's rect, returned as one
  `zoom-inputs` value (nil while no output is laid out).
- `fresh-plan` is unchanged and returns the rule plan. Commands use it.

The cell holds one plan, as now. The rule plan is an unpublished query value,
as `fresh-plan` already is, so ADR-004's "the plan is the only published
geometry" holds for the shown plan.

Existing tests that read `fresh-plan` (through `fresh-visible-p` in
`t/fixtures/wm.lisp`) ask what the next arrange would lay out. They run no
manage sequence and set no mark or request, so for them the rule plan is the
shown plan, and they stay as they are. A test that asserts what a zoom puts on screen calls
`show-zoom` directly or runs `arrange` and reads `cell-plan`. Pointer
hit-testing (SL-012) asks what is on screen and reads `cell-plan`; see § Code
impact for the ordering.

<!-- doctrine:section sec-04 -->
## Client state

River needs two things from orrery: `fullscreen` / `exit_fullscreen`, which
change how river draws the window, and the `inform_*` requests, which tell the
client its state so it can restyle itself. All six are window-management state
and may only be sent in a manage sequence.

### The transition diff

```lisp
(defun plan-zoom-of (plan window)
  "The zoom PLAN shows WINDOW in, or nil."
  (let ((zoom (plan-zoom plan)))
    (and zoom (eq window (car zoom)) (cdr zoom))))

(defun zoom-operations (plan informed output)
  "The operations that bring each window of PLAN from the zoom INFORMED maps
it to, to the zoom PLAN shows it in: none for a window already there. OUTPUT,
opaque here, is the output a :fullscreen operation names.")
```

For a window whose informed zoom differs from its desired zoom, the
operations are those that end the informed zoom followed by those that start
the desired one (DEC-151):

| | operations |
|---|---|
| end `:maximized` | `(:inform-unmaximized window)` |
| end `:fullscreen` | `(:inform-not-fullscreen window)` `(:exit-fullscreen window)` |
| end `:fullscreen-lost` | `(:inform-not-fullscreen window)` |
| start `:maximized` | `(:inform-maximized window)` |
| start `:fullscreen` | `(:inform-fullscreen window)` `(:fullscreen window output)` |

Each state has one way to end and each zoom one way to start, and every
transition is an end followed by a start; maximised to fullscreen is "end
maximised, start fullscreen". A client is never told it is in two zooms.

`zoom-operations` walks the windows **of the plan** only. A live window in no
shown plan (all its contexts are hidden) gets no operation and keeps its
informed zoom (DEC-152). Two reasons:

- Ending fullscreen with `exit_fullscreen` needs a size and a position (see
  below), and a window outside the plan has no rect to take them from.
- Switching away from a context and back would otherwise reconfigure the
  client twice.

River draws a window fullscreen only while it is fullscreen *and* not hidden
(river `WindowManager.zig:561`), and render hides every window outside the
plan, so a hidden fullscreen window is not on screen. If the window is next
shown in a cell where it has no zoom, that manage sequence ends the zoom with
a rect from the plan.

### In the manage sequence

```mermaid
sequenceDiagram
  participant River
  participant WM as orrery (manage)
  participant Client
  Client->>River: set_fullscreen
  River->>WM: fullscreen_requested
  Note over WM: set the flag,<br/>clear the window's fullscreen marks in every cell
  River->>WM: manage_start
  Note over WM: arrange: replan (shown plan),<br/>arrange-operations, zoom-operations
  WM->>River: propose_dimensions (every entry)
  WM->>River: inform_fullscreen, fullscreen(output)
  Note over WM: informed-zoom := :fullscreen
  River->>Client: configure (fullscreen, output size)
  River->>WM: render_start
  WM->>River: show, set_position, hide others
```

`arrange` sends `arrange-operations` and then `zoom-operations` of the plan
it just stored, passing a lookup from a window to its `informed-zoom` as
`informed` and the
laid-out output's proxy as `output`, and then sets each plan window's
`informed-zoom` to `(plan-zoom-of plan window)`. A plan shows a zoom only
when `wm-zoom-inputs` is non-nil, which needs a laid-out output, so a
`:fullscreen` operation always has one. `send-operation` gains the six cases and
stays a translation: each operation carries what its request needs, as
`:position` carries its coordinates. River applies a manage sequence's window state as
a whole (`Window.zig:831` reads the final state), so the order of the two
lists within the sequence does not matter.

Arrange and render need **no special case for a fullscreen window**. They go
on proposing its plan rect (the output rect) and positioning it. River
ignores both while the window is fullscreen: it takes the size and position
from the output (river `Window.zig:831`, `:974`; the protocol says the
requests "shall not affect" a fullscreen window). When the zoom ends, the
same sequence's proposal and the following render's position carry the tiled
rect. That is what `exit_fullscreen` asks for: it wants both in the same
manage sequence, and rendering state, a position included, "is applied with
the next render_finish request" whichever sequence set it (protocol,
`river-window-management-v1.xml:64-67`), so a position set in the render that
follows lands in the same frame. This drops the suppression DEC-147
described; the outcome on screen is the same.

### The four client events

Each handler in `src/river/river.lisp` calls one function in `src/wm/`:

```lisp
(defun client-requests (wm window zoom on-p)
  "Record that WINDOW's client asked to enter (ON-P) or leave ZOOM, and clear
ZOOM's mark on every occurrence of WINDOW.")
```

The two maximise handlers call it only while `*client-maximize*` is true.
Clearing the marks walks the contexts that hold the window
(`window-contexts`) and edits each cell's tree with `tree-set-marks`, passing a
function that clears ZOOM (`with-mark marks zoom nil`). The other zoom's marks stay (DEC-157).

The handlers request no manage sequence: river follows each of these events
with `manage_start` (protocol text of all four events), as it does for title
and app id.

### What clients are told orrery supports

River tells each client which requests the window manager honours, and
advertises all four (window menu, maximise, fullscreen, minimise) when the
window manager never says. Adoption therefore sends `set_capabilities` to
each new window, beside `set_tiled` and `use_ssd`: `fullscreen` always, and
`maximize` when `*client-maximize*` is true (DEC-156). Window menu and
minimise are not advertised, because orrery ignores both. A change to the
variable affects windows adopted afterwards.

### Boundaries

- A window that closes drops out of the plan and of `live-windows`; nothing is
  sent for it.
- **An output is removed.** River then ends fullscreen itself for each
  window that was fullscreen on it, as if `exit_fullscreen` had been sent
  (protocol, `fullscreen`). The client is still told it is fullscreen. Every
  fullscreen window is on the laid-out output (see the next point), so when
  the removed output is the one laid out before the removal, the
  output-removed handler records
  exactly that: each window informed `:fullscreen` becomes
  `:fullscreen-lost`. The removal of any other output changes no informed
  zoom. The handler compares before it drops the output from `wm-outputs`
  (`river-output-v1-removed`), since afterwards `laid-out-output` names a
  survivor. The handler sends nothing.
  `zoom-operations` stays the only place client state is sent from: the next
  plan that holds the window ends `:fullscreen-lost` with
  `inform_not_fullscreen` alone, and then starts whatever the plan shows, a
  fresh `fullscreen` included. A window that closes meanwhile is never in a
  plan, so nothing is sent for it. A window in a hidden context stays
  `:fullscreen-lost`, and so told fullscreen, until a plan next holds it; it
  is not on screen in that time.
- `informed-zoom` records no output. With one laid-out output every
  fullscreen window is on it. A second output (IMP-004) must make the output
  part of what was informed.
- A client that asks for fullscreen before it is adopted has its flag set by
  the event; the first plan that holds it shows the zoom.
- `*client-maximize*` is read when a maximise event arrives. Turning it off
  at the REPL leaves a maximise flag already set in place until the client
  asks to unmaximise with the variable on again; the user's maximise `:off`
  still hides it. It is meant to be set in the init file.

<!-- doctrine:section sec-05 -->
## Marks through tree edits and context moves

### One copying constructor

`child` gains the slot, and the six sites that rebuild a child field by field
move to one constructor that copies every slot and overrides the named ones
(DEC-143). Five are in research R-1: `reitem`, `tree-set-weight`,
`child-plus-weight`, `fresh-child` and `group-children`. The sixth is
`tree-group`, which re-creates each member it takes from another container.

```lisp
(defstruct (child (:constructor child (item &optional (weight 1) marks)))
  (item nil :read-only t)
  (weight 1 :read-only t)
  (marks '() :type marks :read-only t))

(defun child-with (child &key (item (child-item child))
                              (weight (child-weight child))
                              (marks (child-marks child)))
  "CHILD with the given slots replaced; CHILD itself when nothing changes.")
```

A slot added later (IMP-069's metadata) is carried by every site without
touching any of them.

The marks are a property list from a zoom to `:on` or `:off`; an unset
dimension is absent, so `'()` is "no marks" and two equal sets of marks are
`equal`. The type keeps DEC-143's typed slot: a misspelt zoom or mark is an
error where it is written, not a dimension nothing reads.

```lisp
(deftype zoom-mark () '(member :on :off))
(deftype marks () '(satisfies marks-p))   ; plist, keys zoom, values zoom-mark

(defun with-mark (marks zoom mark)
  "MARKS with ZOOM's mark set to MARK (a zoom-mark, or nil to unset it);
MARKS itself when ZOOM already has that mark.")

(defun tree-set-marks (tree window function)
  "TREE with the marks of WINDOW's child replaced by FUNCTION of them; TREE
itself when WINDOW is not in it or the marks are unchanged.")
```

`with-mark` checks its zoom and mark, and returns MARKS itself when nothing
changes, so `tree-set-marks` sees an unchanged edit as unchanged whatever the
key order. `marks-p` accepts a property list whose keys are distinct zooms
and whose values are zoom-marks.
`tree-set-marks` is built on `edit-holder`, as `tree-set-weight` is. Its
three callers pass a function: a client request clears one zoom
(`with-mark ... zoom nil`), a toggle sets the toggle table's marks
(§ Commands), and `move-to-context` copies the source's marks.

### What each edit does to the marks

The weight describes the place; the marks describe the occurrence (DEC-144).

| edit | weight | marks |
|---|---|---|
| resize (`tree-set-weight`, `child-plus-weight`) | changes | kept |
| a subtree below changes (`reitem` with the new container) | kept | none: a child holding a container has no marks |
| move within the cell, re-entry (`fresh-child`) | reset to 1 | kept |
| group (`group-children`) | the group child sums its members | members keep theirs; the group child has none |
| group a window from another container (`tree-group`) | 1 | kept: read from the window's child before it is removed |
| collapse of a one-child container | the outer child's | **the inner child's** |
| `attach-to-context` | 1 | none: a new occurrence |
| `move-to-context`, destination does not hold the window | 1 | the source's marks travel |
| `move-to-context`, destination already holds it | unchanged | the destination keeps its own; the source's go with the source occurrence (DEC-153) |

**Invariant:** marks are non-empty only on a child whose item is a window.

Two sites need more than a mechanical change.

`tree-group` removes the members that are outside the anchor's container and
builds `(child window)` for each (`src/model/tree.lisp:372`). It must look
up each such window's child in the tree as it was, and pass `(fresh-child
old)`, which keeps the marks.

Collapse is the other. Today it re-items the outer child with the
inner child's item (`src/model/tree.lisp:471`), which would keep the outer
weight and lose the inner marks. It becomes `(child-with inner :weight
(child-weight outer))`.

`move-to-context` today attaches and then detaches, and `tree-insert` makes a
new child. To carry the marks, the move reads the source child's marks first
and sets them on the destination after the attach with `tree-set-marks`.
Attach itself is unchanged.

The window's request and informed zoom are window state, so none of these
edits touches them.

<!-- doctrine:section sec-06 -->
## Commands and focus

### The toggles

```lisp
(defun toggle-fullscreen () ...)   ; Super+f
(defun toggle-maximized () ...)    ; Super+m
```

Both act on the focused occurrence in the current cell (DEC-148). Each reads
what the occurrence shows and sets marks (DEC-157), in one
`tree-set-marks` call on the current cell's tree whose function computes
`(occurrence-zoom window marks requested-p)` from the marks it is handed and
returns `toggled-marks`:

| the occurrence shows | `toggle-fullscreen` sets | `toggle-maximized` sets |
|---|---|---|
| nothing | fullscreen `:on` | maximised `:on` |
| maximised | fullscreen `:on` | maximised `:off` |
| fullscreen | fullscreen `:off` | fullscreen `:off`, maximised `:on` |

The result on screen is the toggle's zoom, or nothing when it was already
shown, with one exception: leaving fullscreen with `toggle-fullscreen` shows
maximised when the maximise dimension is still on, by its mark or by the
client's request. A user who maximises, goes fullscreen and leaves it
returns to maximised, as a client does.

The table is one pure function in `src/model/tree.lisp`, beside the other
mark functions, `toggled-marks`, from the marks, the shown
zoom and the toggle's zoom to the new marks; `tree-set-marks` applies it.
One command helper takes the zoom; the two commands are its two calls. With no
focused window they do nothing. The plan is evaluated from the primary seat's
history, as tab activity is today, so a toggle from a second seat sets marks
the plan does not show (IMP-075). Both keys are free in the default keymap.
Both commands are facade exports. The perturbation script already empties
the root keymap as a whole, so the two bindings need no new row;
`*client-maximize*` adds one (STD-001).

### Directional focus

`focused-neighbour` already passes `fresh-plan`, the rule plan, to
`plan-neighbour`, so directional focus needs no change (DEC-137). From a
window showing a zoom, focus moves to its neighbour in the tiled layout. That
neighbour becomes the cell's active window, so the zoom stops showing. Moving
back shows it again.

### Other commands while a zoom is shown

Move, resize, split, group and `cycle-rule` edit the tree and read the rule
plan, as now. Their effect is real but not visible until the zoom stops
showing. No command is disabled and none ends the zoom: a special case here
would be new behaviour with no decision behind it. A directional move keeps
the window focused, so its zoom keeps showing (the marks are kept, § Marks).

<!-- doctrine:section sec-07 -->
## Chrome

Chrome is derived from the shown plan (`wm-desired-chrome` reads `cell-plan`),
so most of it follows with no change.

| chrome | under a shown zoom | why |
|---|---|---|
| tab bars | not drawn | `placed-bars` reads `visible-entries`; every container entry is hidden |
| selection outline | not drawn | `selection-outline` finds its entry among `visible-entries` |
| rings of hidden windows | not on screen | they are decorations of their window, and river hides a hidden window's decorations |
| rings of a maximised window | drawn at its border box | a maximised window keeps its border |
| rings of the fullscreen window | not derived | DEC-146 |

The one change: `ring-strips` skips the window that `plan-zoom-of` says
is fullscreen. This amends DEC-041/DEC-043 (rings for each window) for that
window.

River also clips a fullscreen window's decorations to the output
(`Window.zig:974`), and the rings lie outside the window's rect, so they
would not be seen either way. Skipping them saves their surfaces and keeps
the derived chrome equal to what is on screen.

The bar is not orrery's chrome. River draws a fullscreen window above the top
layer-shell layer, which covers a top-layer bar such as the default noctalia
bar. A bar on the overlay layer would show over fullscreen (IDE-019).

<!-- doctrine:section sec-08 -->
## Verification

Decisions are tested as pure functions; the headless suite covers only what
nothing else can (the requests river receives).

### Pure tests (`t/`)

| behaviour | key cases |
|---|---|
| `marked-p` | unset follows the request; `:on` and `:off` override it either way |
| `occurrence-zoom` | no marks show the request; a fullscreen `:off` shows nothing over a fullscreen request; a maximise `:on` shows maximised under no request and fullscreen under a fullscreen request; marks of one dimension leave the other's request in force |
| `requested-zoom` | fullscreen over maximised; neither gives nil |
| `toggled-marks` | the six cells of the toggle table, each checked by the zoom `occurrence-zoom` then shows; leaving fullscreen returns to a maximise still marked |
| `show-zoom`: no zoom | returns the rule plan itself (`eq`) |
| `show-zoom`: maximised | the active window's rect equals the rect of a sole tiled window in the same area and style when the root has no reserve, and also covers the reserve of a tabbed root; every other window and every container entry is hidden and keeps its rect |
| `show-zoom`: fullscreen | the active window's rect is the output rect; `plan-zoom` names it |
| `show-zoom`: not active | a marked window that is not the active window gives the rule plan |
| `render-operations` on a shown plan | the zoomed window is shown and positioned at its rect; every other window is hidden |
| `show-zoom`: nested | the active window inside a tabbed container inside a split is found and covers the root |
| marks survive edits | for each tree edit in a table (resize, directional move, regroup within and across containers, insert beside a marked window, swap, promote, collapse, rule change), every surviving window's marks are unchanged |
| `with-mark`, `tree-set-marks` | set and clear one dimension, leaving the other; `tree-set-marks` returns the tree itself when nothing changes |
| `hidden-entry`, `hidden-placement` | every slot but `visible-p` equals the original's; in a shown plan, every hidden entry and placement equals the hidden copy of the rule plan's |
| marks type | `with-mark` rejects a zoom or mark outside its type; returns its argument itself when nothing changes, in either key order |
| `zoom-operations` | each of the six transitions between nil, maximised and fullscreen; `:fullscreen-lost` to nil, to maximised and to fullscreen; `:fullscreen` names the given output; no operation when informed equals desired; a window not in the plan gets none |
| chrome | no tab bar, no outline and no rings for the fullscreen window; a maximised window keeps its rings |
| directional focus | from a window showing a zoom, the neighbour is its rule-plan neighbour |

The "marks survive edits" table is the guard against research R-1: a new
rebuild site that drops a slot fails it.

### WM and command tests

- `toggle-fullscreen` and `toggle-maximized`: the three rows of the toggle
  table each; fullscreen `:off` over a client request; a toggle changes the
  focused occurrence's marks only, and the window's other occurrences keep
  theirs.
- A client fullscreen request clears the fullscreen marks in every cell that
  holds the window and leaves the maximise marks; a maximise request does the
  same for maximise only under `*client-maximize*`, and is dropped without
  it.
- The browser example of § State: a user-maximised window whose client
  enters and leaves fullscreen shows maximised, then fullscreen, then
  maximised.
- The switcher preview (DEC-155): a pending switch onto a marked window shows
  its zoom and informs its client; stepping away ends it on screen;
  cancelling restores it.
- Informed only on change: a second `arrange` with nothing changed sends no
  zoom operation.
- Output removal: removing the laid-out output turns each window informed
  `:fullscreen` into `:fullscreen-lost`; removing another output changes no
  informed zoom.
- Adoption sends the capabilities: fullscreen alone, and with maximise under
  `*client-maximize*`.
- REQ-015, tiled case: enter fullscreen, leave it, and the window's placement
  equals the one before.
- `move-to-context`: the marks travel to a new occurrence; an existing
  destination occurrence keeps its own.
- Context switch: no zoom operation for a window that leaves the shown plan.

### Headless

One test: a fullscreen toggle sends `inform_fullscreen` and `fullscreen` in a
manage sequence, and the reverse sends `inform_not_fullscreen` and
`exit_fullscreen` with a proposal in the same sequence.
`t/fixtures/requests.lisp` gains the six requests, so no test calls real
river.

### Test independence

Tests bind `*client-maximize*` and supply their own keymap; none reads the
shipped default (STD-001, the project's standing rule). Marks are layout
independent (DEC-136), so the `show-zoom` tests use one layout plus the
nested case, not one per rule.

### Closure evidence

Zero warnings (POL-001); the default-perturbation run green with the
`*client-maximize*` row (POL-002).

<!-- doctrine:section sec-09 -->
## Code impact and governance

### Code impact

| path | change |
|---|---|
| `src/model/tree.lisp` | the `zoom`, `zoom-mark` and `marks` types; `child` gains `marks`; `child-with`; `marks-p`, `with-mark`, `toggled-marks`, `tree-set-marks`; `reitem`, `fresh-child`, `group-children`, `tree-set-weight`, `tree-group` and collapse use `child-with` |
| `src/model/resize.lisp` | `child-plus-weight` uses `child-with` |
| `src/model/rule.lisp` | `hidden-placement` |
| `src/model/plan.lisp` | `plan` gains `zoom`; `hidden-entry`; `requested-zoom`, `marked-p`, `occurrence-zoom`, `show-zoom`, `plan-zoom-of`, `zoom-operations`; the active-child walk moves here |
| `src/model/chrome.lisp` | `ring-strips` skips the fullscreen window; `active-window` uses the moved walk |
| `src/wm/wm.lisp` | window gains `fullscreen-requested-p`, `maximize-requested-p`, `informed-zoom`; `wm-zoom-inputs`; `arrange` sends zoom operations and records informed zooms; `send-operation` gains six cases; `*client-maximize*`; `client-requests`; adoption sends `set_capabilities` |
| `src/wm/cell.lisp` | the `zoom-inputs` struct; `replan` gains the keyword `:zoom` and applies `show-zoom` |
| `src/wm/context.lisp` | `move-to-context` carries the marks |
| `src/river/river.lisp` | handlers for the four client events; the output-removed handler, when the removed output was the laid-out one (compared before it is dropped), marks fullscreen windows `:fullscreen-lost` |
| `src/commands/commands.lisp` | `toggle-fullscreen`, `toggle-maximized`; default bindings |
| `src/packages.lisp` | exports |
| `scripts/perturb-defaults.lisp` | one row: `*client-maximize*` |
| `t/fixtures/requests.lisp` | the six requests; `set_capabilities` among the adoption requests |
| `t/` | the tests of § Verification; `t/layers.lisp` facade export list gains the two commands; `t/plan.lisp` plan slot table gains `zoom`; the exact adoption request sequence in `t/seat.lisp` gains `:set-capabilities` |

Layering (ADR-003): every decision above is a pure function in
`src/model/`. `src/wm/` chooses inputs, stores the plan and sends requests.
`src/river/` only translates events. The model never sees the window struct:
it gets a lookup function.

### Ordering with SL-012

SL-012 (pointer interaction) is in design review and hit-tests what is on
screen. Whichever slice lands second makes pointer hit-testing read
`cell-plan`. If SL-013 lands first, SL-012's design takes that as given; if
SL-012 lands first, SL-013's plan includes the change.

Settled (QUE-009, reconcile): a Super+drag, swap or resize, on a window
showing a zoom does nothing. `drag-start-site` refuses a plan that shows a
zoom (SL-012, RV-064 F-11); `t/drag-session.lisp` pins it. Live check by the
user, 2026-12-07. IMP-088 holds the remaining seam: `drag-finish` compares
the shown plan with a rule plan.

### Governance

| record | how it binds | follow-through |
|---|---|---|
| ADR-003 | pure decisions below, appliers above | met as described above |
| ADR-004 §1 | "the tree holds structure, order, weights and rules" | REV at reconcile adds per-occurrence marks (DEC-149) |
| ADR-004 §6 | the plan is the only published geometry | the shown plan is the stored plan; the rule plan is a query value |
| ADR-005, DEC-100 | per-occurrence state on the child, client state on the window | the state table in § State |
| ADR-002 | window-management requests only in a manage sequence | zoom operations are sent from `arrange` |
| DEC-027, REQ-014 | directional focus over visible windows | DEC-137 reads "visible" as visible in the rule plan; amendment link at reconcile |
| DEC-041, DEC-043 | rings for each window | DEC-146 amends for the fullscreen window; link at reconcile |
| REQ-019 | no tiled window overlaps the bar | REV at reconcile excepts a shown fullscreen window |
| REQ-015 | fullscreen honoured, exit restores | tiled half here; floating half stays open for IMP-053 |
| STD-001, STD-002, STD-003 | tests supply config, state behaviour, share fixtures | § Verification |
| POL-001, POL-002 | zero warnings; perturbation run | closure evidence |

### Decisions this design rests on

DEC-135 to DEC-138, DEC-140 to DEC-157; DEC-139 is superseded by DEC-141.
Where a later decision amends an earlier one, this design states the current
meaning: DEC-157 (marks per dimension) over DEC-142/143/148/150;
DEC-150 (request flags, maximise policy) over DEC-141/142/145/147;
DEC-151, DEC-152 and DEC-156 (transitions, off-screen windows, capabilities)
over DEC-147; DEC-153
refines DEC-144; `:fullscreen-lost` adds a fourth informed value to DEC-151's
three, for river ending fullscreen on its own; DEC-154 renames "mode" to "zoom" in DEC-145 and DEC-147,
because "mode" already means a keymap mode in this code.

### Open points for review

- **Arrange and render without a fullscreen special case** departs from
  DEC-147's wording on the strength of river's source and the protocol text.
  The headless test is the check.
- **Ring skip for the fullscreen window** is kept as DEC-146 decided,
  although river's clip makes it invisible either way.

