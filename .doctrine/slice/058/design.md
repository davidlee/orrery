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
3. A monitor that is not connected and not held, whose cells hold no leaf (no window and no embed)
   and have no displacement (below), is forgotten with those cells. Displays met once do not pile up. The last monitor is never
   forgotten.
4. A held context is one of the sequence. Removing it releases the hold.
5. A blank context is kept while it is the shared context, a monitor holds it, or it is last in the
   sequence. Today only the current one and the last are kept. That is not enough: while the user is
   on a held monitor the shared context is not current, and collecting it would switch every
   following monitor.

### What is worked out, never stored

| question | answer |
|---|---|
| `focused-monitor` | the first connected monitor of `wm-monitors`; the first of all when none is |
| `shared-context` | the first of `wm-contexts` |
| `monitor-context` | the monitor's held context, else the shared one |
| `current-context` | the context of the focused monitor |
| `presented-cell` of a monitor | the cell of its context there; of the focused monitor by default |

`current-context` and `presented-cell` keep their names and their meaning for the one-display case,
so the user's config and about 40 callers stand. Exactly one context is current.

Focusing a held monitor does not raise its context in `wm-contexts`, since the first of that list is
what the following monitors show.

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
it enters. It is the first of these that shows the context or would after a switch to it:

1. the monitor it comes from;
2. the context's `last-monitor`;
3. the connected monitor used last.

When none qualifies, it is the monitor the window comes from. A window sent from a held display to
another context so lands where a switch will show it, and does not wait unseen behind the hold.

`move-to-context`, `carry-to-context`, new windows and window claims all ask this one function.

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

An output is **connected**, for the rest of this document, when it has an identity and a size.

### Matching

`matched-monitors` is a pure function in `src/model/monitor.lisp`. It takes the identities of the
outputs that have just been identified and those of the monitors with no output, and answers which
goes with which. It first sorts the outputs by connector, then makes four passes over them all, so the
order in which they are given does not matter:

1. description and connector are both the same;
2. the description is the same: the monitor takes the new connector. Of several, the one used last;
3. a monitor with no identity yet takes the first output left;
4. any output left becomes a new monitor, with empty cells.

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
2. Each monitor that has just gained its output **takes back** its windows.
3. If any monitor is connected, each one that is not, and still has a leaf in its cells, is
   **displaced**: its leaves move to the host, the connected monitor used last.
4. Forget the monitors that rule 3 of the model allows.

With nothing connected, step 3 does nothing, so nothing moves (DEC-528). When one display returns
and others do not, steps 2 and 3 give it its own windows and then theirs.

### Displacing a cell

A *leaf* is a window or an embed (a tile that shows another context's cell). Both are displaced and
return by the same rules. A cell with only an embed in it is displaced too.

For each context, the tiles of the cell enter the host's cell as one container, the **group**, last
in its root, so their arrangement is kept inside it. Floats are appended with their boxes, which are
fractions of the area and so need no conversion. The seats' focus history follows, so the window that
had the keyboard still has it.

Two things are recorded:

- The emptied cell keeps a **displacement**: its tree and floating list as they were. This is a
  record, not a membership. No reader that asks which cells hold a window sees it, so a window is
  never counted twice.
- The group's child, and each float's, gains an **origin**: the id of the monitor it came from.
  `origins` is a new slot of `child`, a list, latest first, and empty everywhere else.

`normalise` dissolves a container left with one child. It leaves a child with origins alone, so a
group stays while it holds anything, even one window. An empty one goes, as any container does.

### Taking windows back

A leaf returns when it is still under an item whose origins include this monitor: in the group, or in
a float that came with it. The saved tree and floats, less the leaves that do not return, go back
into the cell, and those that do return leave the host. The tree functions already close the gap a
missing leaf leaves. What returns has the origins it was saved with. What the user has added to the
group stays, and this monitor leaves the group's origins, so the group dissolves if one child is left.

So a leaf has been *moved by the user*, and stays, when it was:

- moved out of the group into another container, or the group was unwrapped;
- floated from the group, or tiled from a float;
- sent to another display or context, or detached. An embed the user removed does not come back.

Reordering and resizing inside the group do not count, and moving the group whole within its cell
does not either. Origins do not cross with an item that the user sends to another cell.

A leaf that both cells held already is not added to the host a second time. It returns to its place
and stays in the host, if its context still holds it. Two embeds are the same leaf when they show the
same cell.

A second unplug needs nothing more. A group is part of the host's tree, so it moves inside the host's
own group. A float has no group round it, so its list of origins does the same work. With displays A,
B and C, a tile `w` and a float `f` that both began on A:

| event | tile `w` | float `f` |
|---|---|---|
| A unplugged, B used last | on B, in the group from A | on B, origins (A) |
| B unplugged | on C, in A's group inside B's | on C, origins (B A) |
| then B returns first | on B, in the group from A | on B, origins (A) |
| and A after it | on A, in its old place | on A, no origins |
| or A returns first | on A, in its old place | on A, no origins |

When A returns first, both go home from C. B's displacement still has places for them, and gives them
up when B returns, since neither is then under an item from B.

### What else follows the monitor

- **Hold.** An unplugged monitor keeps its hold and shows it again on return. Meanwhile its windows
  are in the host's cells of their own contexts, as any others are.
- **Shown pad.** It stays recorded, and shows again on return.
- **Fullscreen.** River ends it when an output goes. `record-lost-fullscreen` compares with the
  output each window was told of, which `window-informed-zoom` now names.

