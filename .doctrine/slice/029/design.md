<!-- doctrine:section sec-01 -->
## What changes, and where the boundary sits

### What the user gets

A window can be **pinned**. It floats above whatever context is current, and it
stays there when the user switches context. It takes focus, clicks and keys like
any other window, and it comes back after a restart. Unpinning gives it to the
current context.

A pinned window is a floating window that belongs to one special context, the
**pinned context**. That context holds windows as every context does, but it is
not one of the workspaces: the user never steps to it, tidying never removes
it, and bars are not told of it. Instead its floats are drawn over the current
context at all times.

### What changes in the program

Today one context is drawn at a time, so orrery evaluates one plan (the value
that says where each window goes) and everything reads that plan. From now on
two are drawn, one above the other. This design calls each level a **tier**:
the **base tier** is the current context, and the **pinned tier** lies over it.
The word is settled by `QUE-015`.

```mermaid
flowchart TB
  subgraph display["the display, bottom to top"]
    direction TB
    base["base tier<br/>current context: its tiles and its floats"]
    pinned["pinned tier<br/>pinned context: its floats only"]
    base --- pinned
  end
  seq["WM-CONTEXTS<br/>the sequence the user steps along"] -->|its first| base
  ov["WM-OVERLAYS<br/>contexts outside the sequence"] -->|the one with role :pinned| pinned
```

The diagram shows which list feeds which tier. Switching context changes what
the upper arrow picks and leaves the lower one alone, which is why a pin
survives a switch without any rule saying so.

### In scope

- contexts stored outside the sequence, and the pinned context among them
- the display: evaluating, drawing, stacking and hit-testing two tiers
- focus across the tiers, and the commands that act on a pinned window
- saving and restoring the pinned context
- `pin` and `unpin` as commands in the user's config, over exported functions

### Out of scope

- The pad slot, a second overlay that can be summoned and dismissed: `SL-030`.
- Hiding a tier: `IMP-127`. Both tiers are always drawn here.
- A pin that stays above a fullscreen window: `IMP-128`. River draws a
  fullscreen window over everything, so it covers the pin.
- More than one output: `IMP-004`.

`IMP-122` comes first. It makes `move-to-context` say which of its outcomes it
took: `:moved`, `:detached` or `:unchanged`, and NIL when a refusal changed
nothing.

### What governs this

| source | how it binds |
|---|---|
| `ADR-002` | one thread owns all state, so everything here runs on it and needs no lock |
| `ADR-003` | which tier draws a window is decided in pure code in `src/model/`; `src/wm/` only sends |
| `ADR-004` | geometry is derived into a plan and never stored elsewhere |
| `ADR-005` | a context has its own tree and floats; the pinned context is one, unchanged |
| `POL-001`, `POL-002` | zero warnings; the default-perturbation run ends green |
| `STD-001` to `STD-003` | tests supply their own config, state behaviour, and share fixtures |

The decisions made for this slice are `DEC-252`, `DEC-253`, `DEC-255` and
`DEC-256` to `DEC-268`. Each section cites the ones it carries out.

<!-- doctrine:section sec-02 -->
## Contexts outside the sequence

This section carries out `DEC-252`, `DEC-258` and `DEC-265`.

### Storage

A context gains one read-only slot, its **role**: `:sequence`, the default, or
`:pinned`. The WM gains one list, `wm-overlays`, holding the contexts whose role
is not `:sequence`. `wm-contexts` keeps its meaning: the sequence, most recently
used first.

```lisp
(defun all-contexts (wm)
  "Every context of WM: the sequence, most recently used first, then the overlays."
  (append (wm-contexts wm) (wm-overlays wm)))

(defun pinned-context (&optional (wm *wm*))
  "WM's context of role :PINNED. Always there."
  (find :pinned (wm-overlays wm) :key #'context-role))
```

The pinned context is made with the WM, by `initialize-contexts` after the first
context is set up, and by restore when the saved file has none. It therefore
always exists, and no reader handles its absence. It has no ordinal (its place
in a sequence it is not in) and no name; the config reaches it through
`pinned-context`, which is exported.

### Which list each reader takes

Two questions hide behind `wm-contexts` today. "Where can the user step?" is
about the sequence. "Which contexts hold this window?" is about every context.

| reads the sequence, unchanged | reads every context |
|---|---|
| `current-context`, `context-sequence`, `last-visited-context` | `window-contexts`, and so `orphans` |
| `find-context` by position | `find-context` by identity or name, `context-by-id` |
| `tidy-contexts`, `add-context`'s next ordinal | `cell-context` |
| `reconcile-workspaces` | `check-context-member` |
| the `contexts` query | `context-cells`, and so `window-cells` and `reap-closed-windows` |
| | `state-snapshot`, the saved state |

`context-cells` is the row to notice. Its name suggests the sequence, but both
of its readers ask about membership. `reap-closed-windows` uses it to take a
closed window out of every cell, so a pinned window whose client exits would
stay in the pinned cell, and the next pass would use a window river has
destroyed.

The `windows` query reports the contexts holding each window. An empty list
there means an orphan, so a pinned window must list the pinned context's id.

### Operations that only the sequence takes

`check-context-member` guards every operation that takes a context. Widening it
for moves would also let a context outside the sequence become current:
`focus-window` on a pinned window would enter the pinned context and put it in
`wm-contexts`. So a second check guards the operations that enter or reorder the
sequence:

| operation | check |
|---|---|
| `enter-context`, `switch-to-context`, `swap-contexts`, `remove-context` | `check-sequence-member`, new: the context is in `wm-contexts` |
| every other operation taking a context | `check-context-member`: it is in `all-contexts` |

The commands in front of these refuse the pinned context with a message and
change nothing, so a user who names it sees a refusal and not an error.

### Operations that place a tile

A context outside the sequence draws only its floats (see *The display*), so a
tile placed in one would vanish from the screen. `DEC-257` keeps such a tree
possible but lets nothing write one by accident. Four operations place tiles,
and each refuses a context outside the sequence, changing nothing:

| operation | what is refused |
|---|---|
| `attach-to-context` | every window, since an attached window arrives as a tile |
| `toggle-floating-in-context` | tiling a float again; floating a tile is allowed |
| `move-items-to-context` | every item, since a container cannot float |
| `move-to-context` | a tiled window that would arrive there |

They share one predicate, so a later overlay that does draw its tree changes it
in one place.

### Key tests

- a context switch, a tidy and a swap leave the pinned context where it is
- a workspace list published with a pin in place has no entry for it
- a pinned window that closes leaves the pinned cell and every seat's history
- a pinned window is not an orphan, and the `windows` query names its context
- attaching a window to the pinned context, or tiling one there, is refused, and
  changes nothing
- switching to, swapping or closing the pinned context is refused, and changes
  nothing

<!-- doctrine:section sec-03 -->
## The display

This section carries out `DEC-256` as `DEC-267` amends it, `DEC-257`, `DEC-259`
and `DEC-260`.

### From one plan to a stack of tiers

A **tier** pairs a cell (one context's windows and layout) with the plan drawn
from it and the windows it holds. The **display** is a list of tiers, bottom to top. It is a pure value
in a new file, `src/model/display.lisp`:

```lisp
(defstruct tier
  cell      ; opaque here, as in a drag: compared with EQ only
  plan      ; what this tier draws
  windows)  ; what it holds, drawn or not

(defun compose-display (tiers)
  "TIERS, bottom to top, each plan less the windows a higher tier holds.")
```

```mermaid
flowchart LR
  subgraph arrange["ARRANGE, once per manage sequence"]
    b["REPLAN the base cell<br/>rule plan, then its zoom"]
    p["REPLAN the pinned cell<br/>floats only, then its zoom"]
  end
  b -->|stored plan| c["COMPOSE-DISPLAY<br/>drop a window a higher tier holds"]
  p -->|stored plan| c
  c --> ops["sizes and zoom requests"]
  c --> ren["RENDER: show, hide, stack"]
  c --> chr["chrome"]
  c --> hit["where a drag starts"]
```

The diagram shows the one point where tiers meet. Each cell is evaluated and
zoomed alone, as today, and stores its own plan. Composition then reads those
plans, and everything to its right reads the composition.

The display is **not stored**. `wm-display` composes it from the cells' stored
plans whenever it is read. Closing a window or moving it empties its cell's
stored plan, which is what stops a pass that fails half-way from drawing a
window river has destroyed. A stored display would need that protection again.

### A window in two tiers

One window may be in the base tier and the pinned tier at once. It is drawn in
the higher one, and the lower tier's plan **omits** it. Omission does the whole
job, because every consumer walks a plan's entries:

| the lower occurrence sends no | because |
|---|---|
| size proposal, zoom request | `arrange-operations` and `zoom-operations` walk the entries |
| show or hide | `render-operations` walks them too |
| ring, shadow | chrome is built from the entries |
| title bar, folded strip | composition drops the bars whose subject is that window |

The window's place in the lower layout stays empty while it is pinned: the cell
still holds it, and its neighbours do not move. The cell's own stored plan also
keeps its entry, so `REQ-038` (a cell's plan has one entry per window it holds)
still holds for it.

The higher tier wins by **holding** the window, not by how the window looks
there or whether its plan has it (`DEC-267`). So if an error leaves the pinned
cell's plan empty, a pinned window is drawn nowhere until the next pass, rather
than in the base. If one pin is maximised, the others are hidden under it, and a base
occurrence of one of them stays hidden too. This is the rule focus uses, so the
two cannot disagree.

### Why a stack and not one joined plan

Joining the tiers' entries into one plan would draw the same picture, but the
result could not be read as a plan:

- `plan-placement` finds a window's *first* entry, which in a joined plan would
  be the covered one.
- A plan names one tree, one focus history, one floating list and one zoom.
  Bars, active children and layers are looked up through them, so a joined plan
  could answer for one tier only.
- Chrome, strips and drags each need to know which cell an entry came from. A
  tier says so; a joined plan would need that recorded per entry.

### Floats only

The pinned context draws its floats and never its tiles. `plan-inputs` is
already the one place that chooses what a plan is evaluated from, so it chooses
the tree too, as its first value: the cell's own tree for a context in the
sequence, and one constant empty tree for any other. `evaluate-cell`, `replan`
and the test of whether a plan is current take the tree from there. A tile that reached the pinned cell anyway is then in no
plan, and is hidden as any window without an entry is (`DEC-094`). That is the
one exception to `REQ-038`.

The empty tree has to be a single constant object. A drag starts only when the
stored plan is current for its tree, which is tested with `EQ`. A fresh empty tree on every pass would make a pinned window
impossible to drag.

The user's config redefines `plan-inputs` (`~/.config/orrery/commands.lisp`) to
narrow the style to each context. That wrapper passes the new value through, and
changes in the same phase.

### Zoom

Each tier's zoom is resolved before composition, so a maximised base window
hides the rest of the base tier and the pin stays above it. A maximised pin
covers both.

A tier shows a zoom only for a window it owns. Suppose a window is pinned, still
held by the current context, and maximised there. Zooming the base for it would
hide every other tile while the window itself is drawn by the pinned tier, so the
workspace would be blank behind a small pin. `show-zoom` is therefore told which
windows a higher tier owns, and answers the ordinary layout when its subject is
one of them. The mark stays on the base occurrence, and applies again once the
window is unpinned.

The client is told the zoom it is drawn in, as today. The base sends nothing for
a window it does not own, so the pinned occurrence decides: a window maximised in
the base and pinned as an ordinary float is told it is no longer maximised, and
told again when it is unpinned. A zoom the client itself requested counts in
both tiers, so it stays while that window is the most recent pin.

River draws a fullscreen window over every other window, but goes on drawing any
shell surface stacked above it, and orrery's chrome is made of shell surfaces. A
pin's ring would stay on screen without its pin. So a tier above one whose plan
shows a fullscreen window draws no chrome.

### The consumers

| consumer | today | target |
|---|---|---|
| `arrange` | replans one cell | replans each shown cell, then sends sizes and zoom requests for each tier of the display |
| `render` | hides every window its plan omits | shows each tier's windows, then hides every window no tier has |
| `wm-desired-chrome` | one plan's chrome | each tier's chrome, joined; a tier is given the focus, the selection and the swap drag only when they are its own |
| the raise order | one plan's stack, then outlines | each tier's stack, bottom to top, then the outlines once |
| `drag-start-site` | hit-tests one plan | hit-tests the tiers top down, and takes the cell and plan of the tier it hit |
| `press-strip` | drops a press from any cell but the current one | accepts a press from any shown cell (see *Focus* for a strip standing for a pinned window) |
| `drag-live-in-p` | needs the current cell | needs the drag's cell to be a shown one, and reads that cell's plan inputs |
| `drag-target`, where a swap lands | hit-tests the drag's plan | none when the point is over a window of a higher tier |
| `write-float-box` | reads the current cell's plan inputs | reads those of the cell it edits |
| `showing-cell` | asks the current cell | asks the shown cells, top down |

`shown-cells` answers the cells on display, bottom to top: the current
context's, then the pinned context's. `presented-cell` keeps its meaning, the
current context's cell.

`showing-cell` asks which cell *holds* a window and never reads a plan, as
today. A command runs before the next `arrange`, when the stored plans still
describe the last pass. For the pinned cell, holding means floating in it.
One function answers the windows a cell holds in this sense, and composition, the
zoom and `showing-cell` all read it.

`raise-operations` splits in two: `stack-operations` for one plan's windows and
chrome, and `outline-operations` for the interaction outlines, which lie above
every tier. `raise-operations` stays as the two appended, for one plan.

`drag-start-site` starts a drag only when every tier it looks through is as the
last render drew it. `wm-rendered-cell` becomes `wm-rendered-cells`, the cells
that render drew, and must equal `shown-cells`; and each tier's stored plan, from
the top down to the one hit, must be current. Between two passes nothing else can
change what is on screen, because river renders after every manage sequence and
before the next, and orrery changes state only inside one.

A swap dropped on a pin does nothing. The base tile beneath is hidden from the
user, so it is no target, just as a tile beneath a base float is none today. The
outline that shows the target and the drop itself share `drag-target`, so neither
can name a tile the other would not.

No drag starts from beneath a fullscreen window: while any tier shows one,
`drag-start-site` answers NIL, which extends today's rule that no drag starts
under a zoom (`QUE-009`).

### Key tests

Pure, over hand-built plans:

- a window in both tiers is kept in the higher and omitted from the lower, with
  its own title bar; a tab bar it shares stays
- a window the higher tier holds is omitted from the lower even when the higher
  tier's plan is empty
- tiers that share no window are left as they are
- the raise order puts every pinned window above every base bar, ring and float,
  and the outlines above all

With a WM:

- a window pinned and still in the base gets one size proposal per pass
- a window in neither tier is hidden; a window in either is not
- a pinned window stays drawn across a context switch
- when the pinned cell's evaluation fails, a window pinned and still in the base is
  drawn in neither, and keeps the keyboard if it had it as a pin
- a maximised base window leaves the pin drawn
- a fullscreen base window leaves no pin chrome on screen, and the pin's ring
  returns when the fullscreen ends
- a window maximised in the base and also pinned leaves the base's ordinary layout
  drawn, and is maximised there again once unpinned; its client is told once of
  each change
- a swap released over a pin changes nothing, and outlines no target
- a drag begun on a pin moves the pin, and one begun beside it reaches the tile
  beneath

<!-- doctrine:section sec-04 -->
## Focus

This section carries out `DEC-253`, `DEC-261` and `DEC-263`, and the switcher
half of `DEC-264`.

### Today

A seat (one user's keyboard and pointer) keeps one focus history: a list of
**occurrences**, each a window in a cell, most recent first. Its focus in a cell
is the first occurrence of that cell. Every reader asks about the current
context's cell, so "where is the keyboard?" has one answer.

With a pin drawn it has two. The seat may remember one window in the pinned cell
and another in the current one, and something has to say which has the keyboard.

### The active cell

The seat gains one slot, `active-cell`: the cell it last took the focus in.
`(setf seat-focus)` writes it, so no caller has to. One reader interprets it:

```lisp
(defun active-cell (seat &optional (wm *wm*))
  "The shown cell that has SEAT's keyboard: the one it last took the focus in, or
the presented cell when that one is not shown.")

(defun keyboard-focus (seat &optional (wm *wm*))
  "SEAT's focus and the cell it is in: (values window cell). The focus in the
active cell, else, when that is an overlay with none, the focus in the presented
cell.")
```

Falling back to the presented cell keeps the slot correct without upkeep. After a
context switch the slot may name the context just left; that cell is not shown,
so the answer is the new current one. If it names the pinned cell, that is still
shown, so a pin keeps the keyboard across the switch.

`enter-context` needs one guard. It raises the incoming context's remembered
window, which would take the keyboard from a focused pin, so it skips that for a
seat whose active cell is an overlay.

### A covered window is neither the focus nor what the layout opens

The current context may remember a window that is now pinned as well. The pinned
tier draws it, so in the base it is **covered**: held by a higher tier than its
cell. `seat-focus-history`, which answers the windows a seat has focused in a
cell, leaves covered windows out.

That one change reaches both readers that must agree. The focus in a cell is the
first window of this list. The layout opens each tab group and fold on the first
window of this list that it holds. So the focused window is always one its layout
is showing. Filtering the focus alone would break that: with a tab group open on a
pinned window, the keyboard would go to a tab behind it.

That holds for the primary seat, whose history the layout follows (`DEC-008`). A
second seat's keyboard may be on a window the layout hides, as it may today. And a
pin behind a fullscreen window keeps the keyboard (`DEC-259`). A cell whose
evaluation fails draws nothing for that pass, and the keyboard stays on its
window, as today: the fault is in the layout and not in the focus.

The effect for the user is that a tab group whose open window gets pinned opens its
next most recent tab. A group remembering no other window opens its first, and if
that one is covered the group shows an empty space. A window entering the
context is placed by the same list, so its place is reckoned from the most recent tile
that is not covered. The saved history is not filtered, so unpinning brings the old order back.

### Taking the focus

`take-focus` and `user-focus` lose their cell argument. They take the window and
resolve the cell themselves with `showing-cell`, so a focus action always lands
where the window is drawn. A window no shown cell holds changes nothing.

When that moves the keyboard to another cell, `take-focus` ends the seat's
gesture, a pending switch or a span being selected, as switching context does. So
no mode outlives the cell it was begun in.

`showing-cell` asks which cell *holds* a window, so it also finds one its layout is
hiding: a folded window, or one behind a zoom. That is wanted, because focusing
such a window is what reveals it.

A press on a folded strip focuses the window the strip stands for. If that window
is covered, the press takes the first window under the strip that is not, so the
fold opens on something; if all are covered, it focuses the pin.

### Losing the focus

When the focused window closes, moves or is unpinned, its occurrence leaves the
history and the next one in that cell answers. Only one case needs writing. When a
seat remembers nothing more in its active cell, `forget-occurrences` clears the
slot, and the keyboard returns to the base.

It is cleared rather than left to the reader's fallback because the slot would
otherwise still name the pinned cell: the next window to be pinned would take the
keyboard, and pinning must not do that.

```mermaid
stateDiagram-v2
  Base: keyboard in the base tier
  Pinned: keyboard in the pinned tier
  Base --> Pinned: focus a pinned window
  Pinned --> Base: focus a base window, or a new window opens
  Pinned --> Base: the last pin the seat remembers goes
  Pinned --> Pinned: switch context, or one pin of several goes
  Base --> Base: switch context, or pin the focused window
```

The diagram shows every way the keyboard changes tier. Pinning the focused window
leaves the keyboard in the base, on the next window remembered there.

### The switcher

`switch-window` starts from the occurrences whose cell is the one showing their
window. The pinned and current cells both contribute, and a window in both appears
once. A window its layout is hiding is offered, as today: choosing it reveals it. A
window the seat does not remember is not offered, also as today, though two
commands reach a pin that is not (see *Reaching the pinned tier*). The seat's present focus is put first, since after a fallback
it may not be the most recent.

While a switch is pending, the keyboard belongs to its candidate's window, in
whichever cell `showing-cell` answers for it. That is asked at every read, so a
window pinned while it is the candidate gets the keyboard where it is now drawn.
`seat-history` raises the window in that cell, `active-cell` answers that cell,
and committing writes both. A candidate no shown cell holds raises nothing.

`focus-last` takes the second of the same list. `swap-last`, which exchanges two
tiles in a tree, keeps reading one cell.

### Key tests

- a click on a pin gives it the keyboard; a click on a tile takes it back, and the
  pin's history is kept
- a focused pin keeps the keyboard across a context switch; an unfocused pin does
  not take it
- pinning the focused window leaves the keyboard in the base
- a pin taking the keyboard while a span is being selected leaves that mode: the
  root keymap is active, and the next key does what it does there
- closing a focused pin focuses the next pin the seat remembers, then the base
- after the last remembered pin goes, pinning another window does not move the
  keyboard
- pinning the open window of a tab group opens its next most recent tab, and the
  keyboard goes there
- with the most recent tile pinned, a new window is placed beside the most recent
  tile that is not
- after any step, the primary seat's keyboard is on a window its tier's plan shows,
  unless evaluating that tier failed
- a press on a strip standing for a covered window opens the fold on another, and
  focuses the pin when there is none
- the switcher offers a window behind a tab or a zoom
- a window pinned while it is the switcher's candidate has the keyboard as a pin,
  while previewed and once chosen; cancelling restores the earlier focus
- the switcher offers base and pinned windows once each, starting from the one
  before the focus

<!-- doctrine:section sec-05 -->
## Commands

This section carries out `DEC-264`, `DEC-266` and `DEC-268`, and does the audit `CHR-032`
asks for: which cell each command means, now that there are two.

### The rule

Commands read `presented-cell` at about twenty places. Each means one of three
things:

| the command acts on | it takes | examples |
|---|---|---|
| the focus or the selection | `focused-cell`, new: the second value of `keyboard-focus` | `close-window`, `move`, `group`, `select-parent`, `start-span` and its family |
| a window | `showing-cell`, as today | `toggle-maximized`, `grow-left`, `focus-right` |
| the current context's layout | `presented-cell`, as today | `set-rule :root`, `cycle-root-rule` |

Most of the first group already do nothing while a float has the focus, and a pin
is a float. `close-window` is the one that matters most: without the change it
would close a base window while the keyboard is in a pin.

A selection belongs to the focus it was made under. Any focus change ends it, so
a run of base tiles ends when a pin takes the keyboard, and `close-window` then
closes the pin alone. Every command that edits the selection's tree does nothing
while a float has the focus, so none of them can write the pinned cell's tree.

### Reaching the pinned tier

| command | behaviour |
|---|---|
| `switch-window`, `focus-last` | range over the windows of both tiers (see *Focus*) |
| `focus-other-layer` | goes round the base's tiles, the base's floats, the pins, and back to the tiles, skipping an empty group and a covered window; picks the group's most recent window, else its first |
| `toggle-pinned-focus`, new | from a pin, to the base's focus; from the base, to the most recent pin, else the first; nothing when there is nothing to go to |
| `focus-left` and its family, `focus-next`, `focus-previous` | stay in the focused window's layer, as today, and pass over a covered window |
| `focus-window`, `raise-or-run` | focus a shown window where it is; otherwise enter the context of the sequence that holds it, as today; refused when only the pinned context does |

A group's first window is the first in its layer's order, as today: the tree's
order for tiles, and the cell's floating list for the base's floats and for the
pins. Both commands reach a pin the seat does not remember, as `DEC-264` asks;
only the switcher and `focus-last` keep to its history.

Passing over covered windows matters for the commands that step: `focus-next`,
`focus-next-sibling`, `focus-left` and their families. Landing on a covered tile
would put the keyboard on its pin, and the next press would step among the pins.
`group` passes over them too, since it looks for a neighbour in the same way.

The new command ships unbound. The choice of group in `focus-other-layer` is a
pure function in `src/model/`, over the groups, the history and the focused
window; it replaces `other-layer-window`.

### Moving a pinned window

The commands that move a window between contexts take as their source the context
that shows it, where today they take the current one:

| command, with a pin focused | effect |
|---|---|
| `move-to-next-context`, `move-to-previous-context` | unpins it into that context, still floating |
| `carry-to-next-context`, `carry-to-previous-context` | the same, and the user follows |
| `attach-to-next-context`, `attach-to-previous-context` | adds it there too, as a tile; it stays pinned |
| `move-window`, no arguments | unpins it into the current context |
| `detach-window`, no arguments | unpins it, with today's warning if no context holds it then |
| `toggle-floating` | unpins it into the current context as a tile, and it keeps the focus |

Next and previous are counted from the current context.

`toggle-floating` does three things in order: `move-to-context`; tile the window
if it floats in the current context once there; then focus it. The last is needed
when the current context already held it. `move-to-context` then only detaches the
pin, which is a departure, and the keyboard would go to whatever the base
remembers first. If the move is refused, nothing else happens.

Pressing the key again floats it there, and does not pin it again.

### `pin` and `unpin`

Both start in the user's config (`~/.config/orrery/commands.lisp`), since `DEC-223`
and `PRD-003` have commands prove themselves there before moving into `src/`.

- `pin` floats the focused window if it is a tile, then moves it to the pinned
  context. A tile whose box cannot be made is left alone.
- `unpin` moves it from the pinned context to the current one, and says which
  outcome `move-to-context` took (`IMP-122`): moved, or only detached because the
  current context already held it.

They need `pinned-context`, `move-to-context`, `toggle-floating-in-context` and
`float-focused-p`. This slice exports `pinned-context`; a name still reached as
`orrery::name` marks a gap to record.

### Key tests

- each command in the first table, run with a pin focused, acts on the pin or does
  nothing, and leaves the base alone
- `focus-other-layer` goes round three groups and back to the tiles, and skips an
  empty one
- with two pins and neither remembered, `focus-other-layer` and
  `toggle-pinned-focus` each go to the first in the floating list
- `toggle-pinned-focus` goes to a pin never focused, and comes back
- with a run of base tiles selected and then a pin focused, `close-window` closes
  the pin alone, and `span-forward`, `group-span` and `set-rule` change neither
  cell's tree nor the run
- `focus-window` on a pinned window leaves the current context current
- each command in the third table has its stated effect; `toggle-floating` has it
  whether the current context held the window as a tile, as a float or not at all,
  and the window has the focus even when the base remembers another first
- from the base, `focus-next`, `focus-left` and `focus-next-sibling` never move the
  keyboard to a pin
- resizing a pinned window by key writes its box, the positive path `CHR-032`
  found untested

<!-- doctrine:section sec-06 -->
## Save and restore

This section carries out `DEC-262`.

### The file

Each context in the saved state gains one field, its role. The file keeps a single
list of contexts, the sequence first and then the overlays:

```lisp
(:id "kx2b9q" :role :pinned :ordinal 0 :name nil :policy nil :visited nil
 :tree (...) :floating ((...)))
```

The format number goes from 2 to 3. A file in format 2 is reported and discarded,
so the first start after this slice begins fresh (`DEC-194`). No migration is
written.

The role is written for every context, and a context without one is read as
`:sequence`. It is the only field a saved context may leave out.

### Reading it back

Two faults matter here, and they are treated differently:

| fault | example | what happens |
|---|---|---|
| the file is malformed | a role that is not a keyword; two sequence contexts with one ordinal | the file is refused, as today |
| the file is sound but cannot be honoured as written | a second pinned context; a role this version does not know | repaired and reported; no window is lost |

Ordinals are checked among sequence contexts only, since an overlay has no place in
the sequence. Ids and names stay unique across the whole file.

The repair is a pure function in `src/model/restart-state.lisp`:

```lisp
(defun partitioned-contexts (contexts)
  "CONTEXTS, saved-contexts in file order, split by role: (values sequence
overlays notes). The first of role :PINNED is the one overlay kept. A later one,
or one of a role not known here, joins the end of the sequence with a fresh
ordinal. NOTES says so for each, naming its id.")
```

The current context is the first of the sequence. The file lists genuine sequence
contexts in most-recently-used order and demoted ones join the end, so that is the
context the user was in.

Two gaps are filled while the contexts are built, before anything is installed: a
file with no sequence context gets a blank one, and a file with no pinned context
gets an empty one. If the pinned context holds tiles, restore reports it and names
the windows. They stay there, hidden, and the report is how the user learns of
them. `move-window`, given the window and both contexts, takes one out.

### Focus after a restart

The seat's `active-cell` is not saved, so the keyboard starts in the base tier. The
saved history is restored whole, pins included, and the base's focus history already
leaves out a window that is pinned (see *Focus*). So the keyboard goes to the first remembered window
that the base really draws, or to none. Restore needs no rule of its own.

### Key tests

Pure:

- a role survives being written and read, and one left out reads as `:sequence`
- two pinned contexts, and an unknown role, are repaired as above, with a note each
- an overlay's ordinal may repeat a sequence ordinal; two sequence contexts' may not

With a WM:

- a pinned window is pinned after a restore, in its box
- the keyboard starts in the base, even when the saved focus was a pin or a window
  that is also pinned
- a file with only a pinned context restores to a blank current context
- a format 2 file is reported and starts fresh

<!-- doctrine:section sec-07 -->
## Verification and impact

### How this is tested

Most of the behaviour is a decision, and is tested as a pure function: composition,
the raise order, the choice of group, and the repair of a saved file. Focus and
commands need a WM but no compositor, and use the existing test WM. Each section
above lists its own tests.

Two kinds of test reach further.

**Generated runs.** `t/properties.lisp` already drives a test WM through random
commands and checks invariants after each. It gains steps that float, pin and
unpin a window, which also closes `CHR-032`'s gap that no generated run ever has a
float. New invariants:

- each window is proposed a size at most once per pass
- each live window is either shown by one tier or hidden
- the primary seat's keyboard is on a window its tier's plan shows, unless
  evaluating that tier failed
- the pinned context is never in the sequence
- the pinned cell's tree holds no window

**One headless run.** Against a real river: pin a window, focus it, and switch
context. The test then checks that the pin is on screen and that typed text
reaches its client. Neither check asks orrery, whose own account is what is being
tested. It is the one test that proves river accepts what two tiers send it.

The existing 50 ms bound on a context switch (`REQ-023`) is checked as it is today.
The second evaluation covers only a handful of floats.

### Code

| path | change |
|---|---|
| `src/model/display.lisp`, new | the tier, composition, the display's render operations |
| `src/model/plan.lisp` | a plan less some windows; `show-zoom` leaves alone a window a higher tier owns |
| `src/model/chrome.lisp` | `raise-operations` split into the stack and the outlines |
| `src/model/tree.lisp` | `other-layer-window` replaced by the choice among groups |
| `src/model/switch.lisp` | the candidate raised is the one its caller resolves |
| `src/model/restart-state.lisp` | the role, format 3, the repair |
| `src/wm/context.lisp` | roles, overlays, the two checks, `shown-cells`, `showing-cell`, refusing a tile |
| `src/wm/seat.lisp`, `src/wm/mode.lisp` | `active-cell`, `keyboard-focus`, resolving in `take-focus`, committing a switch across cells |
| `src/wm/cell.lisp` | the tree becomes an argument of evaluation |
| `src/wm/wm.lisp` | `plan-inputs`, `arrange`, `render`, chrome by tier |
| `src/wm/drag.lisp` | a drag's site is found among the tiers |
| `src/wm/restore.lisp` | building and saving overlays |
| `src/commands/commands.lisp`, `src/commands/queries.lisp` | `focused-cell` and the showing context; `toggle-pinned-focus` |
| `src/packages.lisp`, `orrery.asd` | exports, and the new file |
| `~/.config/orrery/commands.lisp` | the `plan-inputs` wrapper; `pin` and `unpin` |

Structs change layout, so a running image cannot be reloaded across this slice. The
note in `src/packages.lisp` that lists such changes gains a line.

### Governance

| record | what changes at reconcile |
|---|---|
| `DEC-115` | "a click focuses its window in the current cell" becomes "in the cell that shows it" |
| `DEC-252` | `DEC-265` narrows which operations accept an overlay |
| `DEC-256` | `DEC-267` amends it |
| `PRD-001` | pinned windows join its list of how a window stays reachable |
| `PRD-002` | its glossary gains *tier* (`QUE-015`) |
| `SPEC-001` | its account of cells and focus assumes one shown cell |
| `REQ-038` | a context that draws only floats has plan entries for its floats only |
| `CHR-032` | closed by the audit in *Commands* |

### Assumptions

- `IMP-122` has landed first, and is an entry criterion for the implementation.
  Without its account of what `move-to-context` did, `unpin` cannot say whether it
  moved the window or only detached it.
- One output, as everywhere in orrery until `IMP-004`.

