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

In scope: the mark and its survival through tree edits (`src/model/`), the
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
| **mark**: what the user asked for this occurrence | the `child` in the cell's tree | `nil` (unset), `:maximized`, `:fullscreen`, `:off` | the toggle commands; cleared by an honoured client request |
| **request**: what the client asked for | the window struct, two flags: `fullscreen-requested-p`, `maximize-requested-p` | booleans | the four client events |
| **informed zoom**: what orrery last told the client | the window struct, `informed-zoom` | `nil`, `:maximized`, `:fullscreen`, `:fullscreen-lost` | the manage sequence, after it sends a transition; the output-removed event (to `:fullscreen-lost` only) |

An *occurrence* is one window in one cell (ADR-005). A window attached to two
contexts has two children and so two marks, but one request and one informed
zoom. Code spells the values as the protocol does (`:maximized`); prose stays
British (DEC-148).

### From state to the shown zoom

Two pure functions in `src/model/` decide what an occurrence shows.

```lisp
;; this type alone lives in src/model/tree.lisp: `child` names it, and that
;; file compiles before plan.lisp, where the two functions below live
(deftype zoom () '(member :maximized :fullscreen))

(defun requested-zoom (fullscreen-p maximize-p)
  "The zoom a client's two request flags ask for: fullscreen over maximised."
  (cond (fullscreen-p :fullscreen) (maximize-p :maximized)))

(defun shown-zoom (mark requested)
  "The zoom an active occurrence shows: its MARK when set (:off shows none),
else REQUESTED."
  (case mark ((nil) requested) (:off nil) (t mark)))
```

`shown-zoom` is DEC-142's "latest act wins", read together with the two
writers:

- A user command sets the focused occurrence's mark to a zoom or to `:off`.
  The mark then overrides the request.
- An honoured client request sets or clears its flag and sets the mark of
  **every** occurrence of the window to `nil`. The request then governs
  everywhere.

`:off` exists so that a user can refuse a client's fullscreen in one context:
with the mark merely unset, the request would show again at once (DEC-148).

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
returns to maximised.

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
(defun show-zoom (plan requested output-rect)
  "PLAN, a rule plan, with the zoom of its active window applied. REQUESTED
maps a window to its requested zoom. OUTPUT-RECT is the whole output. PLAN
itself when its active window shows no zoom, or it has no window.")
```

The steps:

1. Find the plan's **active child**: start at the first container entry (the
   root) and follow each entry's `active` child until it holds a window. This
   is the walk `active-window` in `src/model/chrome.lisp` already does; that
   function moves to `src/model/plan.lisp` and returns the child, so one walk
   serves both. The walk agrees with "the most recent window of the cell's
   history", because `active-child` picks the child that holds the most
   recent window at any depth.
2. Resolve `(shown-zoom (child-mark child) (funcall requested window))`.
   When it is nil, return `plan`.
3. Otherwise build a new plan:
   - the active window's placement is visible, with the zoom's rect;
   - every other window placement keeps its rect and becomes hidden;
   - every container entry keeps its rect and reserve and becomes hidden;
   - `zoom` is `(window . zoom)`.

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
child's mark and the `requested` lookup, because the caller would otherwise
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
  ModeInputs["zoom-inputs: requested lookup, output rect"] --> Replan
  Replan -->|"show-zoom"| CellPlan["cell-plan: the shown plan"]
```

- `replan` takes the two extra inputs and stores `(show-zoom rule-plan
  requested output-rect)`. It stays one of the two writers of the stored plan.
- `zoom-inputs` in `src/wm/wm.lisp` chooses them, as `plan-inputs` chooses
  the others: a function from a window to `(requested-zoom ...)` of its two
  flags, and the laid-out output's rect.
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

(defun zoom-operations (plan informed)
  "The operations that bring each window of PLAN from the zoom INFORMED maps
it to, to the zoom PLAN shows it in: none for a window already there.")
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
| start `:fullscreen` | `(:inform-fullscreen window)` `(:fullscreen window)` |

Each state has one way to end and each zoom one way to start, and every
transition is an end followed by a start; maximised to fullscreen is "end
maximised, start fullscreen". A client is never told it is in two zooms.

`zoom-operations` walks the windows **of the plan** only. A live window in no
shown plan (all its contexts are hidden) gets no operation and keeps its
informed zoom (DEC-152). Two reasons:

- Ending fullscreen with `exit_fullscreen` needs a size and position in the
  same sequence, and a window outside the plan has no rect to take them from.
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
  Note over WM: set the flag,<br/>clear the window's marks in every cell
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
it just stored, and then sets each plan window's `informed-zoom` to
`plan-zoom-of`. `send-operation` gains the six cases; `:fullscreen`
names the laid-out output. River applies a manage sequence's window state as
a whole (`Window.zig:831` reads the final state), so the order of the two
lists within the sequence does not matter.

Arrange and render need **no special case for a fullscreen window**. They go
on proposing its plan rect (the output rect) and positioning it. River
ignores both while the window is fullscreen: it takes the size and position
from the output (river `Window.zig:831`, `:974`; the protocol says the
requests "shall not affect" a fullscreen window). When the zoom ends, the
same sequence's proposal and the following render's position carry the tiled
rect, which is what `exit_fullscreen` asks for. This drops the suppression
DEC-147 described; the outcome on screen is the same.

### The four client events

Each handler in `src/river/river.lisp` calls one function in `src/wm/`:

```lisp
(defun client-requests (wm window zoom on-p)
  "Record that WINDOW's client asked to enter (ON-P) or leave MODE, and clear
the user's marks on every occurrence of WINDOW.")
```

The two maximise handlers call it only while `*client-maximize*` is true.
Clearing the marks walks the contexts that hold the window
(`window-contexts`) and edits each cell's tree with `tree-set-mark window
nil`.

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
  (protocol, `fullscreen`). The client is still told it is fullscreen. The
  output-removed handler records exactly that: each window informed
  `:fullscreen` becomes `:fullscreen-lost`. The handler sends nothing.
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

<!-- doctrine:section sec-05 -->
## Marks through tree edits and context moves

### One copying constructor

`child` gains the slot, and the six sites that rebuild a child field by field
move to one constructor that copies every slot and overrides the named ones
(DEC-143). Five are in research R-1: `reitem`, `tree-set-weight`,
`child-plus-weight`, `fresh-child` and `group-children`. The sixth is
`tree-group`, which re-creates each member it takes from another container.

```lisp
(defstruct (child (:constructor child (item &optional (weight 1) mark)))
  (item nil :read-only t)
  (weight 1 :read-only t)
  (mark nil :type (or null zoom (eql :off)) :read-only t))

(defun child-with (child &key (item (child-item child))
                              (weight (child-weight child))
                              (mark (child-mark child)))
  "CHILD with the given slots replaced; CHILD itself when nothing changes.")
```

A slot added later (IMP-069's metadata) is carried by every site without
touching any of them.

```lisp
(defun tree-set-mark (tree window mark)
  "TREE with the mark of WINDOW's child set to MARK; TREE itself when WINDOW
is not in it or already has that mark.")
```

It is built on `edit-holder`, as `tree-set-weight` is.

### What each edit does to a mark

The weight describes the place; the mark describes the occurrence (DEC-144).

| edit | weight | mark |
|---|---|---|
| resize (`tree-set-weight`, `child-plus-weight`) | changes | kept |
| a subtree below changes (`reitem` with the new container) | kept | none: a child holding a container has no mark |
| move within the cell, re-entry (`fresh-child`) | reset to 1 | kept |
| group (`group-children`) | the group child sums its members | members keep theirs; the group child has none |
| group a window from another container (`tree-group`) | 1 | kept: read from the window's child before it is removed |
| collapse of a one-child container | the outer child's | **the inner child's** |
| `attach-to-context` | 1 | none: a new occurrence |
| `move-to-context`, destination does not hold the window | 1 | the source's mark travels |
| `move-to-context`, destination already holds it | unchanged | the destination keeps its own; the source's goes with the source occurrence (DEC-153) |

**Invariant:** a mark is non-nil only on a child whose item is a window.

Two sites need more than a mechanical change.

`tree-group` removes the members that are outside the anchor's container and
builds `(child window)` for each (`src/model/tree.lisp:372`). It must look
up each such window's child in the tree as it was, and pass `(fresh-child
old)`, which keeps the mark.

Collapse is the other. Today it re-items the outer child with the
inner child's item (`src/model/tree.lisp:471`), which would keep the outer
weight and lose the inner mark. It becomes `(child-with inner :weight
(child-weight outer))`.

`move-to-context` today attaches and then detaches, and `tree-insert` makes a
new child. To carry the mark, the move reads the source child's mark first
and sets it on the destination after the attach with `tree-set-mark`. Attach
itself is unchanged.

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
what the occurrence shows, `(shown-zoom mark requested)`, and sets the mark:

| the occurrence shows | `toggle-fullscreen` sets | `toggle-maximized` sets |
|---|---|---|
| nothing | `:fullscreen` | `:maximized` |
| maximised | `:fullscreen` | `:off` |
| fullscreen | `:off` | `:maximized` |

One helper takes the zoom; the two commands are its two calls. With no
focused window they do nothing. The plan is evaluated from the primary seat's
history, as tab activity is today, so a toggle from a second seat sets a mark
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
the window focused, so its zoom keeps showing (the mark is kept, § Marks).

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
| `shown-zoom` | unset mark shows the request; a zoom mark overrides the request; `:off` shows nothing over a fullscreen request |
| `requested-zoom` | fullscreen over maximised; neither gives nil |
| `show-zoom`: no zoom | returns the rule plan itself (`eq`) |
| `show-zoom`: maximised | the active window's rect equals the rect of a sole tiled window in the same area and style when the root has no reserve, and also covers the reserve of a tabbed root; every other window and every container entry is hidden and keeps its rect |
| `show-zoom`: fullscreen | the active window's rect is the output rect; `plan-zoom` names it |
| `show-zoom`: not active | a marked window that is not the active window gives the rule plan |
| `render-operations` on a shown plan | the zoomed window is shown and positioned at its rect; every other window is hidden |
| `show-zoom`: nested | the active window inside a tabbed container inside a split is found and covers the root |
| marks survive edits | for each tree edit in a table (resize, directional move, regroup within and across containers, insert beside a marked window, swap, promote, collapse, rule change), every surviving window's mark is unchanged |
| `tree-set-mark` | sets, clears, and returns the tree itself when nothing changes |
| `zoom-operations` | each of the six transitions between nil, maximised and fullscreen; `:fullscreen-lost` to nil, to maximised and to fullscreen; no operation when informed equals desired; a window not in the plan gets none |
| chrome | no tab bar, no outline and no rings for the fullscreen window; a maximised window keeps its rings |
| directional focus | from a window showing a zoom, the neighbour is its rule-plan neighbour |

The "marks survive edits" table is the guard against research R-1: a new
rebuild site that drops a slot fails it.

### WM and command tests

- `toggle-fullscreen` and `toggle-maximized`: the three rows of the toggle
  table each; `:off` over a client request.
- A client fullscreen request clears the user's marks in every cell that
  holds the window; a maximise request does so only under
  `*client-maximize*`, and is dropped without it.
- Adoption sends the capabilities: fullscreen alone, and with maximise under
  `*client-maximize*`.
- REQ-015, tiled case: enter fullscreen, leave it, and the window's placement
  equals the one before.
- `move-to-context`: the mark travels to a new occurrence; an existing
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
| `src/model/tree.lisp` | the `zoom` type; `child` gains `mark`; `child-with`; `tree-set-mark`; `reitem`, `fresh-child`, `group-children`, `tree-set-weight`, `tree-group` and collapse use `child-with` |
| `src/model/resize.lisp` | `child-plus-weight` uses `child-with` |
| `src/model/plan.lisp` | `plan` gains `zoom`; `requested-zoom`, `shown-zoom`, `show-zoom`, `plan-zoom-of`, `zoom-operations`; the active-child walk moves here |
| `src/model/chrome.lisp` | `ring-strips` skips the fullscreen window; `active-window` uses the moved walk |
| `src/wm/wm.lisp` | window gains `fullscreen-requested-p`, `maximize-requested-p`, `informed-zoom`; `zoom-inputs`; `arrange` sends zoom operations and records informed zooms; `send-operation` gains six cases; `*client-maximize*`; `client-requests`; adoption sends `set_capabilities` |
| `src/wm/cell.lisp` | `replan` applies `show-zoom` |
| `src/wm/context.lisp` | `move-to-context` carries the mark |
| `src/river/river.lisp` | handlers for the four client events; the output-removed handler marks fullscreen windows `:fullscreen-lost` |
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

DEC-135 to DEC-138, DEC-140 to DEC-156; DEC-139 is superseded by DEC-141.
Where a later decision amends an earlier one, this design states the current
meaning: DEC-150 (request flags, maximise policy) over DEC-141/142/145/147;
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

