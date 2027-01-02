<!-- doctrine:section sec-1-what-changes -->
## What changes

Today orrery lays windows out on one display, the first that river sizes, and ignores the
others. After this slice every connected display shows a layout. A context (a named place for one
task's windows) keeps a separate arrangement on each display, and a switch of context changes all of
them, except a display the user has put on hold. Focus and windows cross between displays.
Unplugging one moves its windows to another display, and plugging it back returns them.

With one display, the user sees nothing new but the commands.

River still owns the displays themselves: which exist, their size, position, scale and power. Orrery
reads those facts and never sets them. It decides which cell each display shows and draws it.

Four terms, used throughout:

| term | meaning |
|---|---|
| **output** | a display as river presents it now. It goes when river removes it |
| **monitor** | orrery's lasting record of a display, connected or not. New in this slice |
| **cell** | one context on one monitor: a tree, a floating list and a camera (ADR-005) |
| **following**, **held** | a following monitor shows the shared context; a held one keeps its own (DEC-525) |

<!-- doctrine:section sec-2-model -->
## Monitors, contexts and cells

### Shape

The diagram shows who holds what. A cell is reached only through its context and a monitor.

```mermaid
classDiagram
  class WM {
    monitors : last used first
    contexts : last used first
  }
  class Monitor {
    id
    description, connector
    output : live output or nil
    held-context : context or nil
    host : monitor or nil
    current-pad, pad-shown-p, pad-summoner
  }
  class Output {
    proxy
    position, size, free area
  }
  class Context {
    cells : one for each monitor
    last-monitor
  }
  WM "1" o-- "1..*" Monitor
  WM "1" o-- "1..*" Context
  Monitor "1" --> "0..1" Output : while connected
  Context "1" *-- "1..*" Cell
  Cell --> "1" Monitor : keyed by
```

- `output` keeps what it has today: river's proxy and geometry. It is made and dropped by river's
  events.
- `monitor` is a new structure in a new file, `src/wm/monitor.lisp`. Everything that must outlive a
  cable is here. The three pad slots move to it from the WM (DEC-526).
- `host` is the monitor that has this one's windows while it is not connected (section 3).
- `held-context` is the hold. A monitor with none follows. There is no separate mode slot that could
  disagree with it. A later free mode (DEC-525) would add one.

### Rules that always hold

1. The WM has at least one monitor. The first is made with the WM and has no identity yet: no
   description and no connector. The first output to be identified takes it, and its cells with it.
   So a WM with no display, and a restart file from before this slice, need no case of their own
   (DEC-528).
2. Every context, the pins and the pads included, has exactly one cell for each monitor. Adding a
   monitor adds a cell to every context; adding a context makes one for every monitor. So
   `(context-cell context monitor)` always answers a cell, and no caller handles its absence.
3. No monitor is forgotten. So a display that returns has its own layout back, in whatever order displays go and
   come, and an empty display that had the focus has it again on return.
4. A held context is one of the sequence. Removing it releases the hold.
5. A blank context is kept while it is the shared context, a monitor holds it, or it is last in the
   sequence. Today only the current one and the last are kept. That is not enough: while the user is
   on a held monitor the shared context is not current, and collecting it would switch every
   following monitor.

### What is worked out, never stored

| question | answer |
|---|---|
| `focused-monitor` | the first connected monitor of `wm-monitors`; when none is, the first with no host |
| `shared-context` | the first of `wm-contexts` |
| `monitor-context` | the monitor's held context, else the shared one |
| `current-context` | the context of the focused monitor |
| `presented-cell` of a monitor | the cell of its context there; of the focused monitor by default |

`current-context` and `presented-cell` keep their names and their meaning for the one-display case,
so the user's config and about 40 callers stand. Exactly one context is current.

Focusing a held monitor does not raise its context in `wm-contexts`, since the first of that list is
what the following monitors show. So `recent-contexts` answers the current context first and then the
others in the list's order, and what ranks contexts by use, the `contexts` query and `last-context`, reads
that. From a held display, `last-context` goes to the shared context.

### Used last

`wm-monitors` is kept most recently used first, as `wm-contexts` is, and by the same `mru-raise`.
One function, `use-monitor`, writes it. It is called when the primary seat takes the focus on a
monitor, and when a command focuses a monitor with no windows. It also writes the current context's
`last-monitor`.

The order answers four questions with one fact: which monitor has the focus, which shows a window
that two shown cells hold (DEC-522), which one acts when none is connected (DEC-528), and which cell
a new embed shows (DEC-519).

### Two arguments on purpose

`context-cell` takes the monitor as a required argument, with no default. Its 60 or so callers today
assume one cell for each context, and each must now say which it means. The compiler finds every one
that has not. They fall into four kinds:

| the caller means | it becomes |
|---|---|
| the cell where the user is | `(context-cell context (focused-monitor))`, or `presented-cell` |
| the cell that holds this window or item | the cell is passed in, not looked up from a context |
| every cell of the context | `(cells-of context)` |
| the cell where something arrives | `(landing-monitor context from)`, below |

The third kind matters most. "Is this context blank?" and "does this context hold the window?" must
ask all of its cells, or a context whose windows are on the other display would be dropped as empty.

### Where a window lands

`landing-monitor` answers, for a context and the monitor a window comes from, the monitor whose cell
it enters. It is the first of these that is connected, and shows the context or would after a switch
to it:

1. the monitor it comes from;
2. the context's `last-monitor`;
3. the monitor used last.

When none qualifies, it is the monitor the window comes from. A window sent from a held display to another context
so lands where a switch will show it, and does not wait unseen behind the hold.

`move-to-context`, `carry-to-context`, new windows and window claims all ask this one function. A dialog opens on
its parent's display instead.

<!-- doctrine:section sec-3-come-and-go -->
## Displays come and go

### From an output to a monitor

River announces an output before orrery can tell which display it is. The sequence shows the gap, and
why an output takes no part in the layout until it is closed.

```mermaid
sequenceDiagram
  participant R as river
  participant O as orrery
  R->>O: output announced, position, dimensions
  R->>O: manage sequence
  Note over O: not identified: not laid out
  R->>O: wl_output(global name)
  O->>R: bind that wl_output
  R->>O: name, description, done
  Note over O: identity known
  O->>R: manage_dirty
  R->>O: manage sequence
  Note over O: settle-monitors matches it, then lays it out
```

The session already gives the WM a function that binds a `wl_seat` by its global name
(`wm-seat-binder`). It becomes one binder that takes the class too, and serves both.

An output is **connected**, for the rest of this document, when it has an identity and a size. Until then a window
whose display may be that output is told no size at all.

### Matching

`matched-monitors` is a pure function in `src/model/monitor.lisp`. It takes the identities of the
outputs that have just been identified and those of the monitors with no output, and answers which
goes with which. It first sorts the outputs by connector, then makes four passes over them all, so the
order in which they are given does not matter:

1. description and connector are both the same;
2. the description is the same: the monitor takes the new connector. Of several, the one used last;
3. a monitor with no identity yet takes the first output left;
4. any output left is a display orrery has not met. While another display is connected it becomes a new monitor,
   with empty cells. With none connected it takes over the monitor used last: its layout, pads, hold and keyboard.
   That monitor's old display then has no layout to return to. The output waits for this while another is not
   identified, since that one may be the monitor's own.

The description is compared without the connector that ends it. An output with no description is
matched by its connector alone (DEC-524).

Outputs identified in different manage sequences are matched in different calls, and a match made is
not undone. So if two displays share a description, and the one on a new socket is identified first,
it can take the other's monitor, and the layouts swap. DEC-524 accepts that for two such displays that
both change sockets; this is the same loss, and as rare.

### One step settles everything

`settle-monitors` runs in each manage sequence, after a restore is applied and before the mailbox is
drained, so every command sees the displays as they are. It compares what is with what should be,
and does not ask which event came:

1. Match the newly identified outputs to monitors.
2. Each monitor that has just gained its output **takes back** its windows, and has a host no more.
3. If any monitor is connected, and no announced output still waits for its identity, each one that is neither
   connected nor has a **host** is given one, the connected monitor used last, and is **displaced**: the leaves in
   its cells move to the host. An output that has no size yet is waited for too.
4. Drop each guest entry (below) of a leaf that its cell no longer holds, and each that names no monitor but the
   cell's own. Then drop each displacement that no guest of its context needs: none is owed to its monitor, or to
   one that is hosted through it.
5. With the same wait as step 3, the primary seat gives up its cell when that is not on the focused monitor. Its
   keyboard then goes to the base of the focused monitor, as when a pad closes (section 5). When a display came or
   went, and the base there shows no window for the keyboard, it takes a pin or the shown pad in sight there, the
   one the seat used last. The order of use is not written. Any other seat gives up its cell when the cell's monitor
   is not connected and another is.

Step 3 waits for identities because of a restart. River announces both displays, and one can be
identified before the other. Without the wait, the windows of the second would move to the first and back,
and be resized twice. If an identity never came, the windows of an unplugged display would stay hidden.
The run on a headless river saw it come within milliseconds.

With nothing connected, step 3 does nothing, so nothing moves (DEC-528). The focused monitor is then the
one used last of those with no host: the display that went last, where the windows of the others are. New
windows open there. **So a monitor with a host has no leaf in its cells**, and what it takes back can
overwrite nothing: whatever puts a window or an embed in a cell takes a connected monitor, or the cell the
window is in, or the focused one.

When one display returns and others do not, steps 2 and 3 give it its own windows and then theirs.

The step is one unit (ADR-006). When it fails, everything is put back, but that no monitor keeps an output river
has removed, and it is tried once more, in one further manage sequence.

### Displacing a cell

A *leaf* is a window or an embed (a tile that shows another context's cell). Both are displaced and
return by the same rules. A cell with only an embed in it is displaced too.

For each context, the tiles of the cell enter the host's cell. Where the host's cell has no tiles, it takes the root
that enters whole, with its rule and params, and keeps its own id: a strip stays a strip. Where it has tiles, those
that enter come as one container, the **group**, last in its root, so their arrangement is kept inside it. Its rule
is what `run-rule` answers for the root, as for any tiles grouped below one: a strip can only be a root, so its
columns become a row of shares. The strip itself stays in the displaced tree and comes back with it. Floats are
appended with their boxes, which are fractions of the area and so need no conversion. Every container that moves
gets a new id: the old one stays in the displaced tree, and both can be live after a return. The seats' focus
history follows.

A host's cell that is left with no guest and no tiles is as a new one: its root has `*default-rule*` and no params,
whatever rule it had before.

The keyboard goes to the focused monitor's own context, by step 5 above: to the window the seat used last in the
cell shown there, else the one its layout shows. That is the window that had it when the focused monitor shows the
cell the window went to. When it shows another, because either display was held, or when the window was in a pad or
was a pin, the keyboard goes to another window. It never stays on one that is out of sight. Where that context shows
no window, a pin or shown pad in sight gets it (step 5).

An unplug does not write the order of `wm-monitors`. A display that returns before the user has focused
anything elsewhere is the focused one again.

When a display came or went, `settle-monitors` runs inside `with-departures`, so a pending switch that previews a
window on a display that goes is ended, as when a pad is hidden.

Two things are recorded:

- The emptied cell keeps a **displacement**: its tree and floating list as they were. This is a
  record, not a membership. No reader that asks which cells hold a window sees it, so a window is
  never counted twice.
- The host's cell gains a **guest** entry for each leaf: the leaf, and the ids of the monitors it is *owed to*.
  `guests` is a new slot of the cell, a list. A leaf with no entry belongs to its cell only.

A leaf can be in both cells already. It is not added to the host a second time. Its entry then names the host's
own monitor too, so the host keeps it when the other display takes it back. Two embeds are the same leaf when
their context id and monitor id are the same (section 6).

A cell that goes can have guests itself. Each leaf takes with it what it is owed to, and what the leaf in the next
host is owed to is added. So one rule covers a second unplug, and the group is a container like any other.

### Taking windows back

When a monitor returns, it takes from the cell where its windows were each guest that is owed to it, or to a monitor
whose windows went there through it. These are the ones it had when it went. Which those are follows `host` alone,
whichever displays are connected, and the host is cleared only when the windows are back: by `standing-monitor`
(section 6), two displays that return together would lose windows from sight.

- The saved tree and floats go back into its cell, less the leaves that do not return. The tree functions already
  close the gap a missing leaf leaves. That gives a window its place. One that leaves the host keeps the marks it
  has there (minimised, fullscreen, maximised), since those are the newer. One that also stays in the host is two
  occurrences, and the one that returns has its saved marks.
- What was owed to those monitors moves with the leaf. If anything is left, the leaf stays in the host too, else it
  leaves it.

So a leaf goes home when it is still in the host's cell, wherever in that layout the user has put it, tiled or
floating (DEC-531). It stays where it is when the user has sent it to another display or context, or detached it:
step 4 has then dropped its entry. An embed the user removed does not come back. A window the user has added
to the group stays, and has no entry.

A window the user places by hand in the host's layout still belongs to its own display (DEC-531). So it goes to the
end of that layout again each time the display is unplugged, until a command sends it to a display or a context.

With displays A, B and C, and in one context a window `w` on A, `s` on both A and B, and `t` on both A and C.
B has no `t`. Each cell of the table says what a display holds and what it is owed to:

| event | on A | on B | on C |
|---|---|---|---|
| at first | `w`, `s`, `t` | `s` | `t` |
| A unplugged, B used last | | `w` (A), `s` (B A), `t` (A) | `t` |
| B unplugged | | | `w` (A), `s` (B A), `t` (C A) |
| then B returns first | | `w` (A), `s` (B A), `t` (A) | `t` |
| and A after it | `w`, `s`, `t` | `s` | `t` |
| or A returns first | `w`, `s`, `t` | | `s` (B), `t` |
| and B after it | `w`, `s`, `t` | `s` | `t` |

### What else follows the monitor

- **Hold.** An unplugged monitor keeps its hold and shows it again on return. Meanwhile its windows
  are in the host's cells of their own contexts, as any others are.
- **Shown pad.** It stays recorded, and shows again on return.
- **Fullscreen.** River ends it when an output goes. `record-lost-fullscreen` compares with the
  output each window was told of, which `window-informed-zoom` now names.

<!-- doctrine:section sec-4-draw -->
## Arranging and drawing

### One display becomes a stack for each monitor

Today the display is one stack of tiers: the current context's cell, the pins, then a shown pad.
Now each connected monitor has such a stack, of its own cells. `display-cells` takes a monitor, and
`shown-cells` joins the stacks of all of them, the monitor used last on top:

```mermaid
flowchart BT
  subgraph B["monitor B, used before"]
    b1["B's context"] --> b2["B's pins"] --> b3["B's pad"]
  end
  subgraph A["monitor A, used last"]
    a1["A's context"] --> a2["A's pins"] --> a3["A's pad"]
  end
  b3 --> a1
```

The order between monitors is not one of drawing, since their outputs do not overlap. It decides who
owns a window that two shown cells hold. `compose-display` already gives such a window to the higher
tier, so the output used last shows it (DEC-522) and no new rule is written.

A `tier` gains one slot, `monitor`, compared with `eq` only. Whatever asks about one output's stack
groups by it:

| function | today | now |
|---|---|---|
| `drawn-tiers` | stops at the first fullscreen tier | stops there within that monitor's stack |
| `zoomed-float-drawn-p`, `easing-possible-p` | ask of the whole display | ask of one monitor's stack |
| `owned-windows` | places a cell that is not shown in the one stack | in its own monitor's stack |
| `pointer-tiers` | every tier | the tiers of the monitor whose output holds the pointer |
| `drag-start-guards-p` | no shown cell is fullscreen | none is on the pointer's monitor |
| `next-tier-window` | goes round every tier | round those of the window's monitor |
| `display-as-rendered-p` | the layers are those last drawn | those of the pointer's monitor are, each with the same open windows |

Which windows a tier owns is always worked out over the stacks of all monitors, and the grouping is done
after. Grouped first, a stack would claim windows that another display shows.

`display-as-rendered-p` guards the start of a drag. Two things follow from a change of the monitor used
last, and it must tell them apart:

- The order of the layers changes, with nothing drawn differently. Compared whole, they would differ, and
  a press on another display could not start a drag. So only the pointer's monitor is compared.
- A window that two displays hold moves to the other. Until the next render, the plans have it where river
  has not drawn it yet, and a press would take hold of a window the user does not see. So
  `wm-rendered-layers` records the windows each layer owned when it was drawn, and those are compared too.

### The area of a cell

`wm-area` and `laid-out-output` go. `(monitor-area monitor)` answers the free area of the monitor's
output, or nil when it is not connected, and `plan-inputs` asks it for the monitor of its cell. Every
other caller of the old two has a cell or a monitor in hand. Plans stay in river's coordinates, which
span all outputs, so nothing is translated.

Zoom is resolved for each cell from its own output's rect. A cell above the keyboard's shows no zoom,
as it would cover the focused window. On a monitor without the keyboard, the test is made against the
cell the keyboard would return to (`monitor-focus`, in the next section). So a fullscreen film stays
fullscreen on one display while the user works on the other.

`window-informed-zoom` records the output with a fullscreen, as `(:fullscreen . output)`. A window
whose monitor changes while fullscreen is so told again.

### Cutting at the edge

What a monitor shows is cut at its output's edge (DEC-527). Whether to cut is decided in one function:

`(cut-rect monitor)` answers the output's rect, or nil when river has no other output. River's outputs count,
identified or not. With nil nothing is cut, and one display draws and sends exactly what it does today. IMP-276
(floats that hang over the edge) changes this function.

With a cut rect, three things are cut, each by what can cut it:

| drawn | cut by |
|---|---|
| a window's content and its shadow | river, by `set_clip_box`: the cut rect in the window's own frame |
| rings, bars, borders and outlines | orrery, by showing part of the surface |
| a window wholly outside the cut rect | orrery, by hiding it |

River's window clip and the content clip in use today are both applied, and river intersects them.
The window clip is sent with each position. When a cut stops, because the other display went, it is
sent once more with no size, which turns it off. The window records that it has one.

A window hidden this way is still visible in its plan. Direction reaches it, and the camera brings it
back, as today.

Popups are not cut. River places each within the output that holds most of its anchor, when the
client allows it.

### Showing part of a chrome item

A `chrome-item` gains a slot `shown`: nil for the whole of it, or the box of it to show, in its own
coordinates. One pure function sets it, `(cut-chrome items rect)`: an item inside the rect is
returned as it is, one outside is left out, and one across the edge gets its `shown` box. Shadows are
passed over, since river cuts them.

Only the applier reads `shown`. It makes the buffer that size, moves the painter's origin, moves the
surface by the same amount, and moves the input region. The painter moves its origin before it turns a
vertical bar, and turns it about the whole item's height, not the buffer's. The input region is set again when
`shown` changes, also when the item's press boxes do not. The item keeps its full size, picture and
origin, so a tab's label is still laid out for the whole tab, and `pressed-region` works as it does.
`same-chrome-content-p` compares `shown`, so an item that slides across the edge is drawn again, and
one that does not cross it is not.

### Keys of chrome

A window is drawn once, so the keys of its rings, shadow and title still name one item. Some chrome
is not of one window, and could now be asked for twice:

- the pad dim, since two monitors can each show a pad;
- a container's bar, border and frame, when one monitor shows a context and another shows an embed of it. Each can
  draw the container, for the windows it owns. One that owns none of them, as another display has them all, does not
  draw it.

These keys gain the monitor's id. The selection outline, a pending split, the drop outlines and the
message follow the keyboard, or the one drag, and stay one for all displays.

### Orrery's message and panels

The message is drawn over the area of the focused monitor, and is not cut. `reconcile-layer-outputs` makes the
focused monitor's output river's default for panels and launchers that name none (DEC-531). It already sends that
request only on a change.

<!-- doctrine:section sec-5-focus-and-moves -->
## Focus and moves across monitors

### The focused monitor

The focused monitor is the one used last. One rule ties it to the keyboard: *the cell a seat last took the focus in,
when it has one, is a cell of the focused monitor*. This is for the primary seat. Today three functions store a
seat's cell: `(setf seat-focus)`, `commit-pending` and `(setf seat-stored-cell)`. They do it through one, which
calls `use-monitor`. A switch of context (`enter-context`) and the close of one (`remove-context`) call it
themselves. Nothing else writes the order.

The seat's cell is cleared when it can no longer have the focus, as when the last window of a pad closes.
Clearing it leaves the order alone, so the focused monitor still says which display the keyboard is on.
`presented-cell` in the seat functions therefore stays the focused monitor's for the primary seat, and
when a pin or a pad gives up the keyboard, it returns to the same display's base. Any other seat uses the
monitor of its own cell, and the focused one when it has none.

**While a switch is pending**, the keyboard previews the candidate, which can be on another display. That
is all the preview moves. The focused monitor, and so the current context, the message and where a new
window opens, stay those of the stored cell. A new window joins an overlay the keyboard is in only when
that overlay is the focused monitor's. The commit stores the candidate's cell, and that moves the focused
monitor. A cancel has nothing to put back.

A monitor with no windows can be focused (DEC-531). The seat's cell becomes that monitor's presented
cell, which has no window to focus, so river is told to clear the focus. New windows open there.
When the last window on a display closes, the keyboard stays there. A click on an empty display does
nothing, since river reports only presses on a window or a surface.

`(monitor-focus seat monitor)` answers the window and cell that get the keyboard when the monitor is
focused: the one the seat used last there, from the stored history, else the one its layout shows
(`cell-window`). It reckons ownership as if the monitor were already the one used last, for which
`shown-cells` takes the monitor to put on top. A window that both displays hold, and that the focused one
shows, moves over when the other is focused (DEC-522). Reckoned before the move, the other display would
seem empty, and the window would arrive there without the keyboard.

A press on a bar first focuses the monitor of the bar's cell in this way, when it is not the focused one,
and then does what it does today. A shared bar has a tab for each window of its container, also one that
another display shows. Such a tab so brings its window to the display that was pressed.

### Switching context

`switch-to-context` changes the shared context. In order:

1. When the monitor that would act, and every connected one, is held, refuse: "All outputs held".
2. Make the context the shared one. Every following monitor now shows it.
3. Focus the first of these that is connected and follows: the context's `last-monitor`; the focused
   monitor; the one used last.

A caller that has a window to focus names that window's monitor, and step 3 takes it instead. So
`carry-to-context` and a jump focus the display their window is on, wherever the context was last used.

Otherwise step 3 gives ADR-005's "returning to a task returns to the right screen", and moves the keyboard off a
held display (DEC-517). With the keyboard in a pinned window or a pad, on a display that is not on hold, it stays
there. A switch that changes display gives the keyboard to the context's own window, not to a pin there.

Asking for a context that is already shared, from a held monitor, does step 3 alone.

`toggle-hold` sets the focused monitor's held context to the one it shows, or clears it. Cleared, it shows the
shared context at once. With the message of section 7 turned on, it says "NAME held" or "NAME released".

### Reaching a window that is not shown

`show-cell` makes a given cell shown. Every jump goes through it: `focus-window`, the pickers and
`raise-or-run`. It is the one place that reads `*jump-behind-hold*`, which is `:release` by default (DEC-532):

```mermaid
flowchart TD
  a{is the cell shown?} -->|yes| z[focus the window]
  a -->|no| b{is its monitor held<br/>on another context?}
  b -->|no| s[switch to its context] --> z
  b -->|yes| o{"*jump-behind-hold*"}
  o -->|:release| r[clear the hold] --> s
  o -->|:bring| m["move the window to the context's<br/>cell on the landing monitor"] --> s
  o -->|:refuse| n[message: NAME is held on CONTEXT]
```

`window-place` today answers a context, which no longer names one place. It answers a cell. Among a context's cells
that hold the window it prefers one whose monitor is not held elsewhere, so a hold is released only when nothing
else will do. With `:bring`, the jump is refused, as a switch is, only when no connected display shows the context
or would after a switch. When one is held on that context, the window goes there and nothing switches (DEC-532).

### Moves name cells

`move-window-to-context`, `move-float-to-context`, `move-items-to-context` and `detach-held` take a
source and a destination context and use each one's cell. They take the two cells instead, and lose
"context" from their names. Their checks, marks and history stay as they are. "The same context,
nothing to do" becomes "the same cell".

One set of functions then serves every move:

| command | destination cell |
|---|---|
| `move-to-context`, `carry-to-context` | the context's, on its landing monitor |
| `move-to-context`, `move-window`, naming a pad that travels | the pad's, where the pad is (`pad-monitor`, section 6) |
| `move-to-output`, `carry-to-output` | the presented cell of that monitor, held or not |
| a move by direction off the edge | the same |

A window leaves the cell it was sent from and no other. A paste adds one, so a pasted window can be in both
displays' cells of a context. `detach-window` is about the context, so it removes the window from all of the
context's cells. `detach-minimised` takes out only what is minimised in the focused display's cell of the current
context; a window shown there through an embed leaves the embed's home. `restore-last` too acts on the focused
display only. A pin sent to another output becomes a pin there: its destination is the pinned context's cell on that
monitor.

A window in two contexts can come to be on two displays. Sent to another display in one of them, it stays on the
first in the other. Carried to that other context from there, it is in that context's layout on both displays.

`toggle-floating` is allowed for a window that is also in a pad or a pin on another display, and refused when it is
in one on the same display.

`carry-to-context` is refused before anything moves when the switch it needs would be. A carry to a cell already on
display needs no switch, and works with every display held. Carrying to a pad by its context name is refused, as
attaching a tile to one is.

### Direction

`monitor-towards` answers the connected monitor next to one on a given side. It gives the rects of the outputs to
`step-towards`, which already chooses between windows. Only a display wholly past the edge on that side counts, and
of two equally near, the one used last.

**Focus.** `focus` looks in the focused cell first, as today. Only when nothing lies on that side, or
the monitor has no window, does it cross. A strip's columns that are off screen are reached before the
next display is, since they lie in the plan.

On the next monitor it takes the window nearest the edge it came over, level with the one it left. The
same `step-towards` chooses, with no overlap allowance, from two things that `crossing` works out, a
pure function:

- **where the step starts**: the edge of the output being left, on the side of the step, as a rect with no
  depth. It is as long as the focused window's extent along that edge, within the output, or as the whole
  edge when there is no window or none of it is within. The window's own rect will not do, since a column
  of a strip can lie beyond the next display.
- **where it can land**: the windows the next monitor shows, each cut to its output's rect, less those wholly
  outside and those a fullscreen or maximised window covers.

With nowhere to land, it focuses the monitor (`monitor-focus`).

**Move.** `travel` answers a *stop* when an item has no place to go on that side: at the end of a root that runs
that way, for the only window, and in a strip, whose root cannot be wrapped. Today the stop is silent, or a refusal
in a strip. Now, if a monitor lies on that side, the selection goes there: into the root of its presented cell,
first when it came from the left or above, last otherwise. The keyboard follows. Only what the focused cell itself
tiles crosses so: not a window inside a floating container, nor a whole embed. With no monitor there the stop is
what it was. The stop at the edge of an embed is not one of these: it takes the selection out of the embed, as
today.

So a move first does everything it does today within the layout, wrapping the root included, and
crosses only at the point where today it would do nothing. A float moved by direction shifts its box
and does not cross; `carry-to-output` sends it.

`reach`, `join`, `split` and `group` stay within their cell.

### Commands

`focus-output`, `move-to-output` and `carry-to-output` take an *output designator*: `next`, `previous`, a side, or a
connector name (DEC-529). `next` and `previous` go round the connected monitors by position, left to right and then
top to bottom. A new parameter type resolves all of these, so the control socket takes them as the keys do. A
designator that names no connected output is refused with a message; with one display, `next` does nothing. Nor does
any designator that names the display the keyboard is on. The sides are `left`, `right`, `up` and `down`.

<!-- doctrine:section sec-6-pins-pads-embeds -->
## Pins, pads and embeds

Pins and pads are contexts outside the sequence, so each already has a cell for each monitor
(section 2). This section says which of those cells a command means. An embed is a tile that shows
another context's cell, called here its **home**. It must now say which monitor's.

### Pins

A window is pinned on the monitor where the user pins it, and shows there only (DEC-521). `pin` sends
the selection to the pinned context's cell on the focused monitor. `toggle-pinned-focus` and
`focus-other-layer` go between the tiers of the focused monitor's stack, and never to another display.

One more rule holds for pins and pads: an overlay has a window in one of its cells at most. A window put
in one leaves the others. The functions of `membership.lisp` that put a window orrery already has into a
cell, the moves and `attach-to-context`, see to it, so `pin`, `send-to-pad` and a paste all keep it.
Without it, a window that is pinned on one display and focused in its own context on another could be
pinned on both. Contexts of the sequence have no such rule: a window can be in several of their cells.

Whether pins show is a flag on the context, as for any floats, so hiding them hides them on every
display (DEC-523).

### Pads

Each monitor has its own `current-pad`, `pad-shown-p` and `pad-summoner`. `shown-pad`,
`(setf pad-shown-p)` and `summon-pad` take a monitor, by default the focused one. So `hide-pad`,
`toggle-show-pad` and the pad half of `tier-shown-p` act where the user is, and two displays can each
show a pad, or the same one.

A pad's definition gains `travels`, true unless `define-pad` says otherwise. A pad with no definition does not
travel (DEC-526). `summon-pad` takes an argument that says whether it does, which the commands fill from the
definition, so the window manager's own code still knows nothing of definitions (DEC-279).

| | a pad that travels | one that does not |
|---|---|---|
| for | one application's window | whatever is sent to it, on each display |
| summoned here | its windows come here from every other monitor | shows this monitor's cell |
| `send-to-pad` puts a window | where the pad is (`pad-monitor`) | in the focused monitor's cell |
| a jump to a window in it | focuses it where it is when in sight, else summons it here | summons it on that window's monitor |

**Travelling** is one step at the start of a summon, `(bring-pad pad monitor)`:

1. Every float in the pad's other cells moves to its cell on this monitor. A box is a fraction of the
   area, so it needs no conversion.
2. The guest entries of the pad's cells are dropped (section 3). The user has called the pad here, so
   replugging a display does not take it back.
3. Every other monitor that has this pad as its current one, connected or not, stops showing it.
4. A claim that waits for the pad's window, below, is moved to this monitor.

A toggle asks only whether the focused monitor shows the pad. When another display shows it, the
toggle brings it here, and a second one hides it.

`show-tier` of the pad tier, and its toggle, bring a pad that travels too. `raise-or-run` told to show pads hides
the pad the keyboard is in only when the window it raises is on that pad's own display.

**Where a pad is.** `(pad-monitor pad)` answers the first of these: the focused monitor, if it shows
the pad; the connected one used last that shows it; the one used last whose cell of it has a window;
the focused monitor.

**A window the pad waits for.** Showing an empty pad starts its application, and a claim waits for the
window. `pad-empty-p` asks about the cell just shown. A new slot of the claim, `monitor`, says where the
window goes. Any other claim has none there and asks `landing-monitor`. The claim's key, which never changes,
is the pad when the pad travels, and the pad and the monitor when it does not.

- A pad that does not travel can so wait on two displays at once, and starts an instance for each. The
  claims match the same windows, so the first to open goes to the older claim, whichever display it was
  started for.
- A pad that travels has one claim. `bring-pad` changes only its `monitor`, so it is found under the same key
  from any display, no second instance starts, and it keeps its place and its token. The window opens where
  the pad was last summoned, also when the pad has been hidden since.
- If that display is unplugged, the window goes to its standing monitor (below). The monitor is kept while
  the claim waits, so a display that returns before the window opens gets it.

`pad-arrival` gives the window the keyboard by today's test, made on the monitor it landed on: the pad is
still shown there, and the seat is where the summon left it. So a pad hidden meanwhile takes no keyboard.

### An embed names a cell

`embed` gains `monitor-id` beside `context-id`, and so does `embedded`, its container in a shown tree.
Both are fixed when the embed is made (DEC-519). `embed-home` is the one function that turns them into
a cell. Everything else about embeds, such as which tree an edit changes and where a new window goes
when the focus is in one, already asks it, and does not change.

`embed-context` gains an optional output designator. Left out, the embed shows the monitor where that context was
last used, its `last-monitor`, or the focused one when that is not connected. `paste-embed` embeds the cell whose
root was copied, so `copied-context-id` gains a monitor id as well.

`attach-embed` refuses, as today, a context in itself, on whichever monitor. It refuses "already shown
here" when an embed in the same cell has the same home. So one context can embed two cells of another.

An embed and the display that shows its home may both be in sight. A window is still drawn once, on
the monitor used last (DEC-522): focusing the other display takes the windows out of the embed, and
coming back returns them.

### An embed whose home is displaced

When the home's display is unplugged, the home's windows move into the same context's cell on the
host. The embed follows them there and shows **that whole cell**, not only the group that came from the
display:

```mermaid
flowchart LR
  subgraph before["DP-3 connected"]
    e1["embed of X · DP-3"] --> h1["X on DP-3:<br/>w1, w2"]
    o1["X on DP-1:<br/>w3"]
  end
  subgraph after["DP-3 unplugged, DP-1 its host"]
    e2["embed of X · DP-3"] --> h2["X on DP-1:<br/>w3, group of w1 and w2"]
  end
  before --> after
```

`embed-home` answers the context's cell on `(standing-monitor monitor)`: the monitor itself while it
is connected or has no host, else its host's standing monitor. The embed is not rewritten. When the
display returns, its home is the old cell again, with the windows that went back.

A window opened through the embed meanwhile belongs to the host's cell, like any other opened there. So it leaves
the embed when the display returns.

- **Why the whole cell.** An embed shows a cell, and edits made through it change that cell's tree. An
  embed of the group would be one of a container, which is not built (IMP-241), and would go empty
  when the user moves the last window out of the group.
- **Two embeds that now have one home.** The first shows it. The second has nothing to show and takes no
  space, as any such embed today.
- **An embed that would show the cell it is in.** It shows nothing, as `embed-home` already answers nil
  for that.
- **The same leaf.** Two embeds are the same for section 3 when their two ids are the same, whatever
  they show at that moment.

An embed is dropped when its context goes, as today. Its monitor cannot go: none is forgotten.

The title is the context's name, with the connector of the standing monitor when more than one output is
connected: `X · DP-3`. So it names the display whose cell is on view. `item-caption` alone decides it.

<!-- doctrine:section sec-7-queries-bar-feed -->
## Queries, the bar and the state feed

What orrery tells other programs keeps its fields and their meaning. Facts about displays are added
beside them. "Current" is still the context the user is on, now the one the focused monitor shows. With
one display, a client that ignores the new fields notices nothing.

### Queries

`outputs` is new. It serves an item for each connected monitor, by position, left to right and then top to
bottom, the order `next` follows:

| field | |
|---|---|
| `name` | the connector, last on the line, so that a picked line names the output to a command |
| `description` | as river's `wl_output` gives it |
| `x` `y` `width` `height` | the output's rect |
| `context` | the id of the context it shows |
| `held` | whether it is held on that context |
| `focused` | whether it is the focused monitor |
| `pad` | the id of the pad it shows, or null |

The others change where they assumed one cell for each context:

| query | change |
|---|---|
| `tree`, `plan` | take an output designator after the context, by default the focused monitor (DEC-529), and answer for that one cell. `next` and the sides are reckoned from the focused one too |
| `contexts`, `pads` | `windows` and `embeds` join all the context's cells, each id once. A pad's `shown` is about the focused monitor |
| `windows`, `orphans` | gain `output`, null for an orphan: the connector of the monitor whose stack shows the window, else null. With nothing connected it stays the last display's |
| `tiers` | is about the focused monitor |

In a window item, `contexts`, `minimised`, `fullscreen` and `maximised` list a context when any of its
cells answers yes.

`tree` names an embed by its title (`item-caption`), so with several displays its line reads `embed "X · DP-3"`. The
first line of `tree` names the output in that case too. `plan` takes the output's rect from the monitor asked about,
and has no items for one that is not connected. Its rects are river's coordinates, as now. A preview of a whole
context asks once for each output, and shows the displays as they lie.

### The bar

One workspace group holds every output, with one list of contexts, and the current one is active
(DEC-531). The code does this already, and `reconcile-workspaces` does not change. A bar's request to
activate a context is a plain switch. When every output is held it is refused with the same message.

### The state feed

The feed compares two snapshots, and a snapshot today assumes one tree for each context and that the
first context of the sequence is the current one. Neither holds any more:

- A `live-context` has a list of cells, each with its monitor's id, its tree and its floating list, in
  place of its one tree and list. `context-suppressed-windows` and `context-zoom`
  answer for one cell, and what a window item lists joins them.
- A snapshot gains `monitors`, a `live-monitor` for each, used last first: its saved facts (next section),
  and, for the feed only, its rect and whether it is connected. The snapshot's one `pad` moves into it.
- `current-context` of a snapshot is worked out from those, by the same rule as in the running WM: the
  context of the focused monitor (section 2), also when none is connected. The rule is
  one pure function that both call, and `tiers` asks it too. So unplugging the only display, held or not,
  changes neither.
- A window's facts gain `output`, as in the `windows` query. `state-snapshot` fills it in one pass over the
  shown cells.

On the wire:

| | |
|---|---|
| `snapshot` | gains `outputs`, the items of the `outputs` query |
| `outputs`, new | the whole list again, whenever any of it differs: a display comes or goes, moves, is held or released, shows another context or pad, or gets the focus |
| a window item | gains `output` |
| `layout_changed` | gains `output`, the connector. It is sent for each cell that changed |
| `window_minimised`, `window_restored`, `window_zoomed` | gain `output` too, and are sent for each cell where the mark changed |
| `window_changed` | is also sent when a window goes from one display to another, and when it loses a mark that it had only in the layout of a display that is unplugged |
| `context_switched` | is sent when the current context differs, also because the focus went to a display held on another one |
| `tier_changed` | is about the focused monitor, so it can follow a change of focus, as it can follow a switch today |

`outputs` comes right after `context_opened`, so no event names a display or a context the client has not heard of.

One event with the whole list, not one for each kind of change, is what `keymap` does too. The list is
short, and a client that draws it needs all of it.

Marks belong to a cell. A window can be fullscreen in a context on one display and maximised in the same context on
another, and one value for the context could not say both. So marks are compared cell by cell, between cells that
hold the window in both snapshots, and the order of the monitors plays no part. A mark that goes with the cell of an
unplugged display gives no mark event. The one `window_changed` for it carries the whole window.

Membership belongs to the context. A window sent to another display within its context stays attached, so
it gives no `window_attached` or `window_detached`. It gives a `window_changed`, tiled or floating, since
its `output` differs. That event is sent only when both outputs are displays: a window that comes into
sight or goes out of it, as many do at each switch of context, gives none, as today.

Orrery's own message with the name of a context, shown when the current one changes, reads the same comparison. So
it also names the context of a held display when the focus goes there. It says too when a hold begins or ends, by a
key or by a jump: "NAME held", "NAME released".

<!-- doctrine:section sec-8-restart -->
## Restart

Orrery saves its state to a file as it changes, and reads it back when it starts again (SPEC-004). A
restart brings back what each display showed, which of them was held, and what an unplug has moved
(DEC-530). The file gets the monitors, and a tree and floating list for each cell. It is format 15.
Formats 8 to 14 are still read. An older build does not read 15, and starts fresh.

### The file

The body gains `:monitors` and loses `:pad`, which each monitor now has for itself:

```
(:monitors (MONITOR ...) :contexts (CONTEXT ...) :windows (WINDOW ...)
 :focus ((CONTEXT-ID MONITOR-ID IDENTIFIER) ...))

MONITOR   (:id :description :connector :held :host :pad)     used last first
          :held is a context's id or nil, :host a monitor's id or nil
          :pad is as today: (:id :shown :keyboard) or nil
CONTEXT   what it has today, less :tree and :floating, and with :last-monitor and :cells
CELL      (:monitor MONITOR-ID :tree TREE :floating FLOATING :guests (GUEST ...) :displaced DISPLACED)
GUEST     (ITEM MONITOR-ID ...)     a window or an embed, and what it is owed to
DISPLACED (:tree TREE :floating FLOATING) or nil
ITEM      as today, but an embed is (:embed CONTEXT-ID MONITOR-ID)
```

A context as saved while DP-3 is unplugged, with DP-1 its host. Window `w3` was on DP-1, `w1` and `w2`
on DP-3. Rules, params and other fields are left out:

```
:monitors ((:id "k7m2xpa" :connector "DP-1" :host nil ...)
           (:id "q4hd9tz" :connector "DP-3" :host "k7m2xpa" ...))
:cells ((:monitor "k7m2xpa"
         :tree (:container "aa" ... ((1 nil nil "w3")
                                     (1 nil nil (:container "bb" ... ((1 nil nil "w1") (1 nil nil "w2"))))))    ; the group
         :floating nil
         :guests (("w1" "q4hd9tz") ("w2" "q4hd9tz"))
         :displaced nil)
        (:monitor "q4hd9tz"
         :tree (:container "cc" ... nil)
         :floating nil :guests nil
         :displaced (:tree (:container "cc" ... ((1 nil nil "w1") (1 nil nil "w2"))) :floating nil)))
```

Not saved, beside what is not saved today: a monitor's rect and whether it is connected, which river
says again; `pad-summoner`; claims, with the monitor they name; and copied windows.

### What is checked

As today, one fault in the file's own structure refuses the whole file, and a reference that leads nowhere
costs only itself.

- **Refused**: no monitor; a context whose cells are not exactly one for each monitor; an id used twice; a
  chain of hosts that does not end at a monitor of the file with no host, as one that goes round would not;
  a leaf in a live cell of a monitor that has a host (section 3), since its return would overwrite it;
  a window held twice in one cell, or in two cells of the pins or of one pad (section 6). A window can be
  in several cells of a sequence context.
- **Dropped**: a held context, last monitor, shown pad, embed, focus entry or what a guest is owed to, whose context
  or monitor is not in the file. Only a file of an older build, or one edited by hand, can name a monitor it lacks.
  This is not done by the decoder but where each reference is used: the restore drops what names nothing it built,
  and a guest goes when the displays settle. Only a pad leaves a note.

So a restore makes every cell the model needs from one the file has, and fills in none.

A window or a container can be both in a displacement and in a live cell, as `w1` and `"cc"` are above. A
displacement is a record, not a membership (section 3). So all the displacements of a file share a table of ids of
their own, and the rules on a window held twice do not count it with the live cells. The minter is given its ids
with all the others, and those of the monitors.

### Reading formats 8 to 14

The header's format decides, and `decode-restart-state` is now given it. A body of format 8 to 14 goes through
`upgraded-body`, a pure function that answers the new shape or a problem. It first checks what it is about to
rewrite, by the old rules: the keys of the body and of each context, and that each focus entry is a pair. So a key
that is missing or given twice still refuses the file, and is not lost in the rewriting. Then it makes one monitor
with no description and no connector, one cell in each context, from its tree and floating list, and moves the pad
and the focus entries onto that monitor, which is also every context's last monitor. The first display to be
identified takes it (section 2, rule 1). Everything it carries over unread, such as a tree, is checked after, with
the new shape. So the other checks and the restore know one shape only. A body of format 15 must have `:monitors`,
and no old key.

That monitor needs an id that is not in the file. It gets a constant of one letter, `"m"`. Orrery has only
ever written ids of seven. The reader accepts a shorter one, so a file made by hand could hold `"m"`, and
would be refused for an id used twice. An embed with no monitor id reads as one of that monitor, in any
format, as other fields left out do. So no old tree is rewritten.

### Shapes in the code

`monitor-facts` holds the fields of MONITOR. A saved state has a list of them, and `live-monitor` includes
it and adds what is for the feed only (section 7), as `live-window-facts` does for a window. `cell-facts`
holds the monitor's id, tree, floating list, guests and displacement. Live and saved contexts both have a list
of those, the trees live in one and as the file holds them in the other, as now.

`same-saved-state-p`, which decides whether to save, compares monitors by value and in order, and the cells of
a context one by one: tree, floating list, guests and displacement by `eq`, since each is replaced whole and never
modified. The rect and the connection are compared only in `snapshot-equal`, so a display that moves publishes
a state and writes no file.

### Applying it

`build-restore` makes the monitors first, then the contexts with their cells, then sets what refers to
either. `install-restore` puts the built monitors in place of the one made with the WM. Each gets its own pad
back, shown or not, and the seat's history is resolved by context and monitor. None of the monitors has an
output yet, so the focused one is the first with no host. The keyboard goes to the pad shown there if it was
in it, as today. That is right also when the first of all was unplugged before the restart, and its windows
and the keyboard were on another.

Then `settle-monitors` runs. An output is to be matched when it has an identity and no monitor has
it, and after an install that is every output. `manage` runs it right after `settle-restore`. So does
`release-restore`, which applies the restore from the mailbox, so the messages behind it see the displays
matched.

No case of a display that came or went meanwhile needs code of its own:

| while no orrery ran | what `settle-monitors` finds | what it does |
|---|---|---|
| nothing changed | each monitor's output is there | matches them; nothing moves |
| a display was unplugged | a monitor with no output and no host | displaces its windows |
| an unplugged one came back | a monitor with a host, which gains an output | takes its windows back |
| a new display was plugged in, beside another | an output that matches none | makes a monitor with empty cells |
| a new one took the place of the only one | the same, with no display connected | gives it the monitor used last |
| all are off | no output | nothing, until one comes |

The camera is not saved (DEC-220). Each cell's starts at the origin and follows the window used last there,
also on a display that does not have the keyboard.

<!-- doctrine:section sec-9-tests -->
## Tests

Most of this slice is decided without river, and is tested so. A few river tests show what only river can:
the order in which it announces and removes a display, what it cuts, and what each client is told (STD-005).
With one display nothing changes. So the tests of today with one display, unit and river, stay as they are but
for the arguments that section 2 adds, and are the evidence for that. A few tests today build two displays and
expect one to be ignored, in `t/zoom.lisp` and `t/layer-shell.lisp`. They are rewritten: the display that is
lost is the one the window was on, and the default for panels follows the focused monitor.

### Fixtures

- `make-test-wm` takes `:outputs`, a list of connector names with rects. The `:area` it takes today stays, for
  one connected display. `sized-output` gives an output its identity.
- `unplug` and `plug` take a WM and a connector. They do to the WM what river's events do, then run
  `settle-monitors`. `plug` is `announce` and then `identify`, which a test of the order calls apart. Every
  test of a display that comes or goes uses these.
- `cell-of` answers the cell of a context, by default the current one, on a connector.
- `with-headless-river` takes `:outputs`, a count, 1 by default, and sets `WLR_HEADLESS_OUTPUTS`.
  `(switch-output display name on-p)` runs `wlr-randr`, which joins `tools` in `flake.nix`, so that the dev
  shell and the jails have it.

### Pure functions

Each has a table of cases, a row for each.

| function | cases |
|---|---|
| `matched-monitors` | the same display on its socket; on another; two alike on their sockets; two alike, one moved; no description; the first monitor, with no identity; a new display; the outputs in either order |
| `cut-chrome` | an item inside, outside, and across each edge; a shadow; no rect |
| the painter and the applier, with a cut item | a vertical bar cut at the top shows the right pixels; a cut that moves while the press boxes stay sets the input region again |
| `crossing` with `step-towards` | an off-screen column of a strip; a focused window that hangs over the edge; displays of unequal height; nothing on the next display |
| `monitor-towards` | two in a row, two stacked, a gap between them, none on that side |
| `upgraded-body` | formats 8 and 14; a missing key, a key given twice, a focus entry that is not a pair: all refused, and so is an old body under a header of format 15 |
| the reader of format 15 | every fault of "What is checked" in section 8, refused or dropped as it says |
| `same-saved-state-p` | a change of one field of a monitor, or of one tree, floating list, list of guests or displacement in a cell that is not shown, each alone: differs; a rect or a connection: the same |
| events between two snapshots | each row of the feed's table in section 7; a move between displays gives no attach or detach |

### Displays that come and go

The worked table of section 3, with displays A, B and C, is a test as it stands: each row an event, each cell
an assertion. Beside it, one test for each of these:

- a window the user sent away or detached stays; one moved within the host's layout, floated or tiled goes home;
- a strip's columns are a row of shares while away where the host has tiles, and a strip where it has none, and the
  strip is back after;
- with every display gone nothing moves, and a new window opens on the one that went last and outlives the
  return of the others, in any order;
- a restart with A and B announced and only A identified: nothing moves, and no window of B is told a size,
  until B is identified, or removed. Once with the restore applied by `manage`, once by `release-restore`;
- the focused display unplugged and plugged back is focused again, also when it has no window, unless the user
  focused another meanwhile;
- the focused display may have no window: the keyboard then has none, and a new window opens there;
- a preview of a switch on another display moves no focus until it is committed, and none when cancelled;
- a hold, a shown pad and an embed of the display are there again after its return;
- a pad that travels, summoned while its display is away, stays where it was summoned when the display returns, also
  when its float was there already; the float of one that does not travel goes home;
- a window sent to a cell where it is a guest already leaves the cell it was sent from, and still goes home;
- an embed of A follows it to B and to C, an edit through it changes the cell on view, and it shows A again;
- a window in one context on both A and B is on both again after A returns, with a restart between; when the user
  removed it on B meanwhile, on neither, though C still has it.

One test carries a whole file of format 14 through the header, the conversion and the restore, then a display
that is identified late, a save and a second read. The file has a tile, a float, an embed and a shown pad with the
keyboard, and all are where they were. One test changes a float on a display without the focus and finds the
change in the file that the saver writes.

One **property test** covers the combinations no list would. It makes a random run of steps: unplug, plug, open,
close, move, float, send to a display or context, switch, hold, summon a pad, and save and restore. Beside the WM
it keeps its own record: for each window and context, its **homes**, the displays it belongs to:

| step | homes |
|---|---|
| open a window | one: the display it opens on |
| send it to a cell that does not hold it | the new display, in place of those that stand on the one it left |
| send it to a cell that holds it already | those that stand on the display it left go, and none is added (DEC-255) |
| summon a pad that travels | one: the display it is summoned on, also when its float was there already |
| summon any other pad; move within a layout, float or tile | no change |

After each step, once no output waits for its identity:

1. for each context, the cells that hold a window are those of the standing monitors of its homes, and each holds
   it once. So a window that is lost, doubled or on the wrong display fails;
2. every context has one cell for each monitor;
3. a monitor with a host has no leaf in its cells, and hosts do not go round;
4. no container id is live twice;
5. the primary seat's cell, when it has one, is on the focused monitor, unless an output waits for its identity;
6. the saved state reads back, and equals what was saved.

The runs start with windows that have two and three homes in a context, as in the table of section 3.

A second one uses only unplugging, plugging and restoring, in any order, and ends with all displays connected: the
trees, floats, holds and pads are those it began with. A root's rule and params are compared only where its cell has
tiles, since a host left blank has the default rule (section 3). No guest is left.

### Each rule in its place

A unit test for each row of the tables in sections 2, 5 and 6: where a window lands; what a switch focuses;
the three values of `*jump-behind-hold*`; what the refusals say; which cell each move reaches; what
`send-to-pad` and a jump do with a pad that travels and one that does not; a second summon from another
display while the application starts, which starts no other when the pad travels, and does when it does not.
They bind the variable themselves (STD-001). `*jump-behind-hold*` and the new keys get their rows in
`scripts/perturb-defaults.lisp`.

These interaction rules are provisional, so each has its own test, and a change of one rule changes one test.
The tests of coming and going assert none of them.

### On river

In a new file, `t/outputs-headless.lisp`, each on two headless outputs:

| test | what only river shows |
|---|---|
| one goes off and comes back | both displays are laid out from the start; the order of river's events; clients are told their new sizes, then the first ones again |
| both go off and come back | a manage sequence with no output, and no window lost |
| a restart with both connected, of different sizes | both identities arrive after a restart, and each client keeps its size |
| a window hangs over the edge | river cuts content and shadow, and the ring is cut to match, in a capture |
| fullscreen on one display while the other is used | river keeps it while the keyboard is on the other display |
| a client sent by `move-to-output` to a display of another size, then `focus-output` there and `wtype` | the client is told its new size while the keyboard stays behind; then the keys reach it |

The capture compares pixels, as the run on the clip box did (notes of this slice). It is the one use of `grim`,
which joins `tools` too.

### What tests cannot show

How two real displays behave with their own cables, sleep and docks. The user tries that on the built session:
unplug and replug, sleep and wake, a restart with one unplugged, and a day's use. The user deferred it until after
the slice, and CHR-063 holds it.

<!-- doctrine:section sec-10-code-impact -->
## Code impact

### New files

| file | holds |
|---|---|
| `src/model/monitor.lisp` | pure: `matched-monitors`, `monitor-towards`, `crossing`, the order `next` follows, and the rule that says which monitor is focused and which context it shows, for the WM and the feed |
| `src/model/displacement.lisp` | pure: the group made from a tree, the guests, what returns and what stays |
| `src/wm/monitor.lisp` | the `monitor` structure, `focused-monitor`, `use-monitor`, `monitor-area`, `standing-monitor` |
| `src/wm/displacement.lisp` | `settle-monitors`: applies the two model files to the WM's cells |
| `src/commands/outputs.lisp` | the output designator, `focus-output`, `move-to-output`, `carry-to-output`, `toggle-hold` |
| `t/outputs-headless.lisp` | the river tests; the unit tests get a file for each source file above |
| `docs/outputs.md` | for the user: several displays, hold, unplugging, the commands |

### Changed files

| file | change |
|---|---|
| `src/river/river.lisp`, `src/session/session.lisp` | the `wl_output` event and its name, description and done; one binder for both classes |
| `src/wm/wm.lisp` | the WM's `monitors` in place of its pad slots; an output's identity; `wm-area` and `laid-out-output` go; plan inputs, zoom, `arrange`, the cut and the message by monitor; `settle-monitors` in `manage` |
| `src/wm/context.lisp`, `src/wm/cell.lisp` | cells by monitor, `last-monitor`, `landing-monitor`, `recent-contexts`, which blank contexts are kept, `switch-to-context`; a cell's guests and displacement |
| `src/wm/scope.lisp` | what a rollback puts back, below |
| `src/wm/seat.lisp`, `src/wm/departures.lisp` | the one writer of a seat's cell; `monitor-focus`; presses |
| `src/wm/tiers.lisp`, `src/wm/tier-visibility.lisp`, `src/wm/drag.lisp`, `src/model/display.lisp` | a stack for each monitor, and what is asked of one stack |
| `src/wm/membership.lisp`, `src/wm/claims.lisp` | moves that name cells; the one-cell rule of overlays; a claim's monitor |
| `src/wm/pads.lisp`, `src/wm/embeds.lisp` | pads by monitor, `bring-pad`, `pad-monitor`; an embed's home by monitor |
| `src/wm/chrome.lisp`, `src/wm/paint.lisp`, `src/model/chrome.lisp` | `cut-chrome`, `shown`, the keys that name a monitor; painting part of an item |
| `src/wm/restore.lisp`, `src/model/restart-state.lisp`, `src/session/restart-state.lisp` | section 8 |
| `src/model/tree.lisp` | an embed's monitor |
| `src/model/{neighbour,lists,geometry,plan}.lisp` | what the above need of them: a step that starts on one display, more than one blank context kept, the part two rects share, a fullscreen's output |
| `src/session/reports.lisp`, `src/session/saver.lisp` | the message of a hold; what differs without a save |
| `justfile` | `just nested 2` has two displays |
| `src/model/events.lisp`, `src/model/control.lisp` | the feed of section 7; the new parameter type |
| `src/commands/{commands,queries,tiers,pads,minimise,projects}.lisp` | each caller of `context-cell` and of the moves says which cell; `show-cell` and `*jump-behind-hold*`; the queries of section 7; `travels` in `define-pad` |
| `src/commands/keymaps.lisp` | the keys of the new commands, which the user chooses |
| `src/packages.lisp`, `orrery.asd` | exports and the new files |
| `scripts/perturb-defaults.lisp`, `flake.nix`, `t/**` | section 9 |
| `contrib/noctalia/picker/**` | a preview of a context asks for `plan` once for each output |
| `docs/{contexts,control-socket,session,architecture,configuration,keys,layout,pointer}.md`, `README.md` | what they say of one display, one cell, the queries, the feed and the format |

`reconcile-workspaces` and `src/wm/workspaces.lisp` do not change.

### What a rollback puts back

A command that fails leaves no trace in what the WM owns (ADR-006). `image-objects` lists the objects that hold
such state. It must now list every cell of a context, not one, and every monitor. The compiler does not find a
type or a slot left out. `t/scope.lisp` fails for a slot that is not classified, in the types it lists, so
`monitor` joins its list. A second test fails a command that has changed each slot below, and finds them all as they
were: the order of two monitors, a cell of a context that is not shown, and that cell's tree among them.

An image copies references only. So `monitors` and `cells` are lists that are replaced whole, never modified.

| type | a rollback restores | it leaves alone |
|---|---|---|
| `wm` | `monitors`, and the monitor id beside `copied-context-id` | `outputs`, as today |
| `monitor` | `output`, `description`, `connector`, `held-context`, `host`, `current-pad`, `pad-shown-p`, `pad-summoner` | |
| `context` | `cells`, `last-monitor` | |
| `cell` | the guests and the displacement, with the tree and floating list | |
| window claim | `monitor`, which `bring-pad` changes | |

Which monitor has an output is orrery's own decision, so it goes back with the host and the trees. After a
failure no monitor has an output that was matched in the unit, and the next manage sequence matches it again and
takes its windows back. A test fails a unit there, on a monitor that has a host.

### The user's config

`~/.config/orrery/commands.lisp` calls `context-cell` with one argument, in the prototype that embeds a context.
It must name a monitor once the new build runs, and not before: the live session loads this file. So it is changed
when the build is promoted.

### Governing text to reconcile

At the end of the slice, by a revision or an amendment that the user agrees:

- ADR-005, that every output shows its cell of one context, and PRD-001, that a switch applies on every output:
  neither holds for a held output.
- SPEC-001 (one laid-out output), SPEC-003 (contexts, pads and overlays), SPEC-004 (the saved state and its format)
  and SPEC-010.
- DEC-093 (one cell for a context), DEC-288 (one dim for the display) and DEC-317.
- ASM-004, which this slice ends.

