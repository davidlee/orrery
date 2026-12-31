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
3. A monitor that is not connected, not held and has only empty cells, with no windows due back to
   it, is forgotten with those cells. Displays met once do not pile up. The last monitor is never
   forgotten.
4. A held context is one of the sequence. Removing it releases the hold. A blank context is kept
   while a monitor holds it, as the current one is kept today.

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

