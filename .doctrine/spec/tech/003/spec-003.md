# SPEC-003: Contexts and the display

<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

A **context** is a named set of windows with its own arrangement. The WM
holds a sequence of contexts, one of them current. It also holds contexts
outside the sequence: the pinned context and pads. The **display** is what
those contexts put on screen. Each connected output shows a stack: the cell of
the context it shows, with the pinned context's cell above it and the shown
pad's cell above that. This spec
states how contexts are held and changed, what orrery remembers of each output
and does when one goes or comes, how windows move between contexts and outputs,
how the display is stacked, and which focus rules follow from what the
display draws.

It is a component of the WM process (SPEC-001), which owns the cell, the
manage sequence and adoption. The arrangement engine (SPEC-002) turns a
cell's tree into a plan. The seat and its focus history belong to the
input spec (SPEC-006). This spec states only the focus rules
that depend on the display, and cites `src/wm/seat.lisp`. PRD-001 gives the
product intent: REQ-006 (named contexts), REQ-007 (a window in several
contexts), REQ-017 (scratchpads) and the reachability invariant. PRD-002
defines `context`, `cell`, `tier` and `active cell`. ADR-005 sets one
layout tree per cell, and ADR-002 keeps all of this state on the WM thread.

```
WM ── wm-monitors ──▶ every display orrery has met, last used first
   ├─ wm-contexts ──▶ the sequence, MRU first (first = shared)
   └─ wm-overlays ──▶ the pinned context, pads
each context ──▶ a cell for each monitor ──▶ tree + floating list + stored plan   (SPEC-001)

each connected output, bottom to top:
  presented cell (the context it shows): tiles, then its floats
  pinned cell:                           floats
  shown pad's cell, if shown:            floats   (+ the dim below its windows)
```

## Contexts

A context is an L2 struct (DEC-091). It holds a read-only id from the WM's
minter, an optional name, a new-window policy, a `visited-p` flag, a
`floats-shown-p` flag (§ Hidden tiers), its style changes, a cell for each
monitor, the monitor it was last used on (`last-monitor`), and a **role**:
`:sequence`, `:pinned` or `:pad` (DEC-258). A sequence context also has an
ordinal, set at creation and exchanged
only by `swap-contexts` (DEC-099).
`context-policy` answers the context's own policy, else
`*new-window-policy*`.

**Style changes** are a context's own values for any of `:inner-gap`,
`:nested-gap` and `:title-bars` (`+context-style-keys+`). `context-style`
answers the style the context's tier draws with (`context-tier-style`), with
them over it. That style is `*style*`, but for the pinned context, whose look
is `*style*` with the style's `:pinned` changes over it (`pinned-style`,
IMP-150). `:pinned` may not change a context's own settings, so the two never
meet. `context-style` answers `*style*` itself when nothing changes it, and the
same object until either is replaced, because plans and drags compare styles by
`eq`. `plan-inputs` reads it through `cell-style`, so a pad follows `*style*`
and the pin its look. Restart state keeps only a context's own changes; the
pin's look comes from the style. `toggle-gaps` and `toggle-title-bars` edit the
changes of the pinned context or the pad when the keyboard is in it, else the
current context's (IMP-216). Opening the gaps drops the context's values, so the
style's own return; a title choice stays whatever `*style*` becomes (IMP-192).

The style's `:classified` entries that match a window are laid last, for each
window or container when the plan is made: over `*style*`, then `:pinned`, then
the context's own changes. So a context's look cannot hide a classification, and
`:pinned` may not hold `:classified`: there is one list for all contexts (DEC-499).

### The sequence

`wm-contexts` is the sequence in most-recently-used order. Its first element is
the **shared** context, which every output shows unless it is held (§ Holding an
output), and its second the previous one (DEC-091). The **current** context is
the one the focused output shows: the shared one, unless that output is held.
`context-sequence` answers it in ordinal order. These rules hold after
every context write (DEC-099, DEC-104, DEC-108):

- The last context in ordinal order is blank: no name, no extension
  attributes, no window and no embed (`context-blank-p`). When it gains a
  window, an embed, a name or an attribute, a new blank context is appended.
- A blank context that is neither last, nor shared, nor held by a monitor is
  removed.
- Exactly one context is current.

These rules, and the overlay rules below, are NF-001 (REQ-053).

Every context, in any role, owns one extension record: the bounded
attribute record of SPEC-001 § Attribute writes, a string-keyed alist
sorted by key, held in the `extension-record` slot and written only by
`merge-context-attributes`. It belongs to the context, independent of its
name, order, cell and windows, and is saved with it (SPEC-004). A write that
changes the record tidies the sequence; a refused or equal write does not
(DEC-414, DEC-415). Deleting the last key:

| Before the write | Result |
|---|---|
| Sequence, named or holding windows or embeds | Retained, with no attributes |
| Sequence, otherwise empty, and shared, held or last | Retained as a blank; collected once none of these |
| Sequence, otherwise empty, and none of these | Removed |
| Pinned or pad | Retained under the overlay rules |

Explicit close (`remove-context`) removes an attributed sequence context.

One key has a meaning here: `project` holds the ID of the context's project, a
string (SPEC-008). The project commands (`src/commands/projects.lisp`) read and
write it, and leave every other attribute alone. They give a project only to a
context of the sequence. An ID that no declaration has is kept, and resolves to
no project; so many contexts may hold one ID, and a renamed project keeps them.
Loading the registry never creates, renames or moves a context (DEC-461).

A pure function in L1, `tidy-sequence`, decides what the rules require.
`tidy-contexts` applies the result. Every context operation ends by calling it,
`enter-context` included.

Names are unique across all contexts, in or out of the sequence. A clash
is refused (DEC-099, DEC-279). `name-context` with NIL removes a name
(DEC-108), except from a pad, whose name is its identity. A context is
found by object, name or 1-based position (`find-context`; a position
never names an overlay), and by id (`context-by-id`).

Only `enter-context` makes a context the shared one. It raises the context in
the sequence, marks it visited, makes an output that shows it the focused one,
ends each seat's gesture, and settles each seat on its remembered focus in the
incoming cell (DEC-095). Focusing a held output changes which context is current
too, and does not reorder the sequence. `recent-contexts` answers the current
one first, and what ranks contexts by use reads that. A seat whose
active cell is an overlay's is not settled: its keyboard stays on the
overlay (DEC-253). `switch-to-context` is `enter-context` with a check and a
choice of output: it is refused when every connected output is held ("All
outputs held"), and it focuses the first of these that is connected and not
held: the output of the window the caller is going to, the context's
`last-monitor`, the focused output, the one used last. With the keyboard in a
pinned window or a shown pad, on an output that is not held, the keyboard stays
there. A switch sends no window request: the next render shows and
hides windows by the plan (DEC-094). `last-context` goes only to a
visited context (DEC-105). Closing a context (`remove-context`) never
closes a client. Windows held only there become orphans, and the WM logs
their count. Closing the last sequence context is refused (DEC-098). Closing a
context that an output is held on releases that hold.

### Contexts outside the sequence

The pinned context and pads are contexts in every structural respect:
id, name, a cell for each monitor, floating lists, membership and saved state.
An overlay holds a window in one of its cells at most: a move or an attach into
one takes it out of the others. They are
stored in `wm-overlays`, not `wm-contexts` (DEC-252). `all-contexts` is
the two lists joined.

- **Membership readers** read all contexts: `context-by-id`,
  `cell-context`, `window-contexts`, `orphans`, `wm-cells` and
  `check-context-member`.
- **Sequence operations** read the sequence only, and refuse an overlay
  through `check-sequence-member`: entering, switching, swapping and
  removing a context (DEC-265). An overlay can never become current.

There is one pinned context, and it always exists. It has no name and no
ordinal. There can be any number of pads (§ Pads). Tidying reads only the
sequence, so an empty overlay persists.

An overlay draws floats only (DEC-257). `context-layers` is the single
place that says which layers a context has, by its role: `(:tiled :floating)`
for a sequence context, `(:floating)` for an overlay. `context-shown-layers`
says which of them it draws now (§ Hidden tiers). Hiding a context's floats
does not change where a tile may be placed. No operation places a tile in an
overlay: one that would refuses instead, through `check-tiles-drawn`.
Restore can install a saved overlay tree that holds tiles. It warns,
naming the entry, and composition still draws only the overlay's floats.

### Workspaces

`src/wm/workspaces.lisp` publishes the sequence to bars over
`river-workspace-v1` (IMP-062). Each sequence context is one workspace,
in ordinal order. Its label is the context's name, else its 1-based
position, and it is active when current. A pure step,
`desired-workspaces`, derives the specs. `publish-workspaces` sends only
what changed. A bar's activate request switches to the context. Overlays
are not published.

## Monitors

A **monitor** is orrery's lasting record of a display, connected or not
(`src/wm/monitor.lisp`; DEC-524). An *output* is the display as river presents
it now. A monitor holds an id, the description and connector river last gave,
its output while it has one, the context it is held on, its host (§ Displays
come and go), and its pad (§ Pads).

- There is always at least one. The first is made with the WM and has no
  identity, and the first output to be identified takes it. So a WM with no
  display needs no case of its own (DEC-528).
- Every context, in any role, has exactly one cell for each monitor.
  `context-cell` takes the monitor as a required argument, so each caller says
  which cell it means. `cells-of` answers all of a context's, and `wm-cells`
  every cell.
- **None is forgotten.** An output that returns has its own layout back, in
  whatever order they go and come.

`wm-monitors` is kept last used first. Only `use-monitor` raises one in it: when
the primary seat takes the focus on a monitor, when an empty one is focused, and
at a switch of context. An unplugging does not. The rest is worked out from that
order, and never stored:

| Question | Answer |
|---|---|
| `focused-monitor` | the first connected one; when none is, the first with no host |
| `shared-context` | the first of `wm-contexts` |
| `monitor-context` | the context the monitor is held on, else the shared one |
| `current-context` | that of the focused monitor |

### Which monitor an output is

River announces an output before it says which display it is, so an output takes
no part in the layout until it has an identity and a size (SPEC-001 § The cell
and its plans). `matched-monitors` (`src/model/monitor.lisp`), a pure function,
then decides, in passes over all the new outputs, so that their order does not
matter:

1. the description and the connector are both those of a monitor;
2. the description is: the monitor takes the new connector;
3. a monitor with no identity yet takes the first output left.

Descriptions are compared without the connector that river puts at their end. An
output with no description is matched by its connector alone. An output that is
none of these is one orrery has not met:

- with another output connected, it gets a new monitor, with empty cells;
- with none connected, it takes over the monitor used last, with its layout,
  pads, hold and keyboard. That monitor's old display then has no layout to come
  back to. The new output waits for this while another is not identified.

### Displays come and go

`settle-monitors` (`src/wm/displacement.lisp`) is the one place where outputs
are matched, windows go home and windows find a host. It runs in each manage
sequence, before the mailbox is drained (SPEC-001 § Manage sequence). It
compares what is with what should be, and does not ask which event came. What
moves is decided by pure functions, `displace` and `take-back`
(`src/model/displacement.lisp`). The docstring of `settle-monitors` has its five
steps.

**An output goes** (DEC-518). Its monitor gets a **host**, the connected one
used last, and for each context what its cell holds enters the host's cell:

- The tiles come as one container, last in the host's root. Where the host's
  cell has no tiles, it takes the root that enters whole, with its rule and
  params, so a strip stays a strip. Floats keep their boxes.
- The emptied cell keeps a **displacement**: its tree and floats as they were.
  This is a record and no membership, so no window is counted twice.
- The host's cell gains a **guest** entry for each window or embed: the ids of
  the monitors it is owed to. One the host held already is not added again, and
  is owed to the host too.

A cell that goes can have guests of its own. They take what they are owed with
them, so one rule covers a second unplugging.

**It returns.** Each window still in the host's cell that is owed to it goes
back to its old place, wherever in that cell the user has put it (DEC-531). One
that leaves the host keeps the marks it has there, the newer ones. One that also
stays in the host takes its saved marks. A window that the user sent to another
output or context, or detached, stays where it is. A host's cell left with no
guest and no tiles has the default rule, whatever rule it had before.

**With nothing connected** nothing moves (DEC-528). The focused monitor is then
the one that went last, and new windows enter its cells.

**When it waits.** Windows move only once every announced output is identified.
After a restart one output can be identified before the other, and the windows
of the second would otherwise move and come straight back.

**The keyboard.** It leaves a cell that is not on the focused output. When an
output came or went, and the focused one's base shows no window for the
keyboard, it takes a pin or the shown pad in sight there. Neither writes the
order of use, so an output that returns before the user has focused anything
elsewhere is the focused one again.

**An embed** whose home's output is away shows the same context's whole cell on
the host (`standing-monitor`).

### Holding an output

`toggle-hold` keeps the context an output shows there while the others switch
(DEC-517, DEC-525). Only the held context is stored. An output without one
**follows**: it shows the shared context. A switch passes a held output by,
moves the keyboard off one, and is refused when all are held. A hold lasts while
its output is away and across a restart. Released, the output shows the shared
context at once.

A jump to a window that a hold keeps out of sight is decided in one place,
`show-cell`, by `*jump-behind-hold*` (DEC-532):

| Value | What happens |
|---|---|
| `:release`, the default | the hold ends, and the output shows the window's context |
| `:bring` | the window moves to the context's cell on an output that shows the context or would. Refused when there is none |
| `:refuse` | a message, and nothing changes |

A window in several cells of a context is looked for first where no hold is in
the way, so a hold ends only when nothing else will do.

### Where a window lands

`landing-monitor` answers which cell of a context a window enters. It is the
first of these that is connected, and shows the context or would after a switch
to it: the monitor the window comes from, the context's `last-monitor`, the one
used last. When none qualifies, it is the one the window comes from. So a window
sent from a held output to another context lands where a switch will show it.

`arrival-cell` answers for a new window or a paste: the overlay the keyboard is
in, when the window joins a float there, else the current context's landing
cell. A dialog opens on its parent's output. `entry-cell` answers for a move to
a context by name: a pad that travels is entered where it is (§ Pads).

### Going to the next output

`focus-output`, `move-to-output` and `carry-to-output`
(`src/commands/outputs.lisp`) take an *output designator*: `next` or `previous`,
which go round the connected outputs by position, left to right and then top to
bottom; a side; or a connector (DEC-529). One that names no connected output is
refused, and one that names the output the keyboard is on does nothing. An empty
output can be focused. What is sent enters the cell that output presents, held
or not. A pin stays a pin there, and a window of a pad leaves the pad.

**By direction** (DEC-520). `focus` looks in the focused cell first, a strip's
columns that are off screen included, and only then goes to the next output on
that side. It lands on the window nearest the edge it came over and level with
the one it left (`crossing`), of those in sight there. A move goes there only
where it would otherwise do nothing (SPEC-002, directional movement): into the
root of the cell presented there, first when it comes from the left or above,
else last, and the user follows. Only what the focused cell itself tiles crosses
so: a float moves its box, and neither a window inside a floating container nor
a whole embed crosses. `reach`, `join`, `split` and `group` stay within their
cell, and `focus-other-layer` and `toggle-pinned-focus` within their output.

`monitor-towards` answers the next output: of those wholly past the edge on that
side, the one opposite the middle of what goes, else the nearest to that point
(`step-towards`), and of two equally near, the one used last. What goes is the
focused window, or for a move the whole selection; only its part within the
output counts. With no window, and for `focus-output`, `move-to-output` and
`carry-to-output`, which name an output by its place beside another, the point is
the middle of the whole edge. A tile that moves sideways out of a stack is first
made as long as the edge, so its place in the stack does not choose the output.

## Membership

A window is a member of a context when one of the context's cells holds it,
either as a leaf of the tree or as an entry of the floating list (DEC-096,
DEC-187). Membership is derived from cells, never stored apart. Each
membership is an **occurrence**, and per-occurrence state lives on its
record: the child for a tile, the floating entry for a float (DEC-100).
A float's box is part of that record, read and written by cell and window
(`floating-box`, DEC-180). `edit-floating` is the only writer of a cell's floating
list: when an entry goes, the window remembers its box (`remember-box`), and its
next float, in any context, starts from it.

- `window-contexts` answers the contexts that hold a window.
  `cell-holds-window-p` asks a single cell.
- A window is **attachable** when it is adopted, not new and not closed
  (`attachable-p`). Only attachable windows can be inserted.
- An **orphan** is an attachable window in no context (`orphans`). It is
  hidden, and `attach-orphans` attaches every orphan to the current
  context. The control interface lists orphans (DEC-117). A window that
  waits for a claim is one until it is placed (§ Window claims).
- A window that a hidden tier holds and no shown one does is not drawn, and
  it is not an orphan: showing the tier reaches it (DEC-252, PRD-001
  reachability invariant).
- **Minimising is per occurrence** (SL-036, REV-043). The `:minimised` mark
  sits on one occurrence, a window's or a container's, in one cell. It
  changes no membership: a minimised window is still held and owned, and
  `owned-windows` and `window-contexts` count it. Suppression, the
  reading of the mark, is in § Focus across tiers.

### Attach, detach and move

There are three operations on one window (DEC-096). A whole float and a set of
tiled items move by operations of their own, described after them:

- **Attach** (`attach-to-context`) adds an occurrence. It refuses, and
  changes nothing, when the destination draws no tiles or a window is not
  attachable. It enters the context's landing cell (§ Where a window lands), and
  a window that another cell of the context holds is left alone. Over
  `attach-to-cell`, it places through `place-in-cell`, which uses the one
  placement decision for adoption, attach and unfloat: the destination's
  policy, anchored on the cell's most recently focused tile, consuming the
  cell's one-shot hint (`entry-position`; DEC-097, DEC-183, DEC-190). An
  attach to the current context focuses the window. An attach elsewhere
  appends it to the seat's history. An attached occurrence starts
  unmarked (DEC-144), so it lands open (SL-036, REV-043, DEC-326).
  The `attach-window` command on a window the current context already
  holds focuses it instead, through `focus-window` (DEC-179), which opens it
  when minimised; it runs outside `with-overlay-focus`. A held window in
  another context is left alone (DEC-380; `place-in-cell` still leaves a held
  window alone).
- **Detach** (`detach-from-context`) removes the window from all the context's
  cells, drops every seat's occurrences in them, and warns once with the count
  of
  windows it orphaned.
- **Move** (`move-window-to-cell`) takes a window from one cell to another and
  from no other cell, and carries the whole occurrence: its marks and
  whether it floats (DEC-187, DEC-153). It returns its outcome (DEC-269):
  - `:unchanged` when source and destination are the same cell. This
    is tested first, before any other check.
  - `:detached` when the destination already holds the window. The
    destination's occurrence stays as it was, except that it is opened
    with `restore-item` if it was minimised (ISS-054), as an arrival lands
    open. The source's goes (DEC-255). So `move-window` and
    `toggle-floating` of a pin's or a pad's window leave the window open
    there.
  - `:moved` otherwise.
  - NIL for a refusal: the window is not attachable, the source does not
    hold it, or a tile needs a destination that draws tiles.

  A move adds the new occurrence before it removes the old one, so the
  window is never in no context (REQ-049). A moved occurrence arrives open:
  the minimised mark is removed on a move, also from every window inside a
  moved container (SL-036, REV-043, DEC-326).

`move-float-to-cell` moves a **whole float**, a window floating alone or a
floating container, between any two cells (DEC-394). `move-window-to-cell` hands
a plain float to it. The float arrives open and still floating, whatever
the destination draws (DEC-396), with its layout, its zoom marks and its box. It
answers the same outcomes and, after `:moved`, a second value: the item that
arrived, a container or a window. When the destination already holds
some of the windows, those stay where they are there and are opened with
`restore-item`, and the rest arrive as the group. A group left with one window
is a plain float in the same box. When the destination holds them all, nothing
arrives, and the outcome is `:detached` (DEC-210, DEC-399).

Only a whole float moves. More than one window of a floating container, short
of all of it, is refused, unless the destination already holds every one of
them: then they only leave the source (DEC-394). One window of a floating
container leaves it: as a plain float for an overlay (DEC-351), as a tile
for a context that draws tiles.

`move-items-to-cell` moves tiled sibling items, windows or containers, with
every window in them (DEC-210, DEC-211). The root never moves. Windows
the destination already holds stay where they are there. Each is opened there
with `restore-item`, unless its own occurrence in the source is marked
minimised: then the destination's mark is kept (DEC-210, ISS-061). A whole
float opens every window it meets. The rest enter
the destination together at `entry-position`, as one run at weight 1 and
with no width of their own, keeping their marks and their inner structure,
weights and widths. Only the commanding
seat's history gains the arrivals, first in its source recency order
(DEC-216). Every seat loses its occurrences of the moved windows in the
source. Each intermediate state is valid, and nothing is rolled back: the
destination is stored and the arrivals remembered before the source's
occurrences go.

A command that moves a window takes the context that **shows** it as the
source (DEC-266), or its home when an embed shows it (§ Embeds). On the pinned context or a pad, `move` and `carry`
therefore move the window, or the whole float selected, out of the overlay. A
move into a pad that travels, by any command that names it, goes where the pad
is (DEC-526). A carry to a cell already on display needs no switch, so it works
with every output held; one whose switch would be refused is refused before
anything moves.
`carry-to-context` refuses a pad and the pinned context as its destination:
`carry-to-pad` and `pin` go there (DEC-395). `attach` adds the window
elsewhere and leaves it in the overlay, and `detach` removes it from the
overlay. `toggle-floating` on an overlay's window moves it into the
current context as a focused tile (DEC-268, DEC-278). It refuses a window that
another overlay also holds on the same output.

`send-to-overlay` sends the selected items into the pinned context or a pad as
one float (DEC-393). Tiles float first, as one container, in the context they
leave; a floating container goes whole. It checks the whole selection before it
changes anything (DEC-397). When the overlay already holds every window, they only
leave the source, and need no box. `pin`, `pin-window`, `send-to-pad` and
`carry-to-pad` share it.

**Moving and showing are separate** (DEC-319). No mover writes visibility.
A command that brings a window into view moves it first, then shows its
tier. For one window the move alone is exported, so a key can be bound to it:
`pin-window` is `pin` without the show.

| Command | Moves by | Then shows |
|---|---|---|
| `pin` | `send-to-overlay` | the pins, after any outcome but a refusal |
| `unpin` | `move-floating-items`, from the pinned context to the current one | what `move-floating-items` shows |
| `move-floating-items` | `move-window` for one window, `move-float-to-cell` for a whole float | the current context's floats, when it is the destination and floats one of the windows (`reveal-float`) |
| `move-window` | `transfer-window` | the current context's floats, when it is the destination and floats the window (`reveal-float`) |
| `toggle-floating` | `toggle-selection-floating` | the current context's floats, when a selected window is now one; nothing when the keyboard was in an overlay |

### Embeds

An **embed** shows the tiles of one cell in another context, as one tile. It
names a context and a monitor, both fixed when it is made (DEC-519). The cell
whose tree holds the leaf is the **host**. The cell it shows is its **home**.
While the home's output is away, the embed shows the whole cell of the same
context on the output that hosts it, and the home again when it returns. (A
monitor's host, § Displays come and go, is another thing.) The home's
floats do not show. SPEC-002 says how the shown tree is made.

```
host   (share-h () a EMBED)        home   (tabbed () x y)
shown  (share-h () a (tabbed () x y))
```

One tree answers three questions about a window elsewhere. For a window in an embed
the answers differ (DEC-482):

| Question | Answer | Read through |
|---|---|---|
| What does the cell show? | The host's shown tree | `shown-forest`: plans, tiers, focus, suppression |
| Which cell holds the window? | The home | `cell-forest`: membership, orphans, saving |
| Which tree does an edit change? | The home's | `holding-cell`, `cell-holding-tree`, `edit-holding-tree` |

So `showing-cell` answers the host, and the focus is recorded there: each host has its
own active tabs. Order, weights, rules and marks are the home's, and every host shows
them. `shown-forest` answers the same tree (`eq`) until a tree it was made from
changes, so a stored plan is still judged current by `eq`.

**The whole embed.** `select-parent` stops at the home's root, which then stands for
the embed. A command that places an item (a move, a swap, a resize, `detach-window`,
`minimise`) then acts on the leaf, in the host (`item-place`). One that arranges
children acts in the home. `detach-window` removes the leaf alone, and `close-window`
does nothing.

**Taking a window out.** Detaching, moving, carrying, pinning or sending to a pad a
window that an embed shows takes it from the home. `toggle-floating` attaches it to
the host as a float. No float holds an embed.

**Crossing the edge** (DEC-483):

| Gesture | What happens |
|---|---|
| Out, by a move or a drag | The window is attached in the host. The home keeps it. |
| In, by a drag | The tile joins the home and leaves the host. Refused when the home floats it. |
| From one embed to another, by a drag | The window moves: its first home gives it up. |
| A new window or a paste, with the focus in an embed | It joins the home. |

A move or a join steps past an embed (DEC-409). A container is not dragged out of an
embed, or from one to another.

**Making one.** `embed-context` takes a context by name, and an output: left
out, the one the context was last used on, or the focused one when that is not
connected. `paste-embed` takes the cell whose root was copied. `attach-embed`
refuses a context without a name, the host's own context, a cell the host shows
in an embed already, and a context that draws no tiles. So one context can embed
two cells of another. An embed that
shows nothing is made, with a warning.

**When the home goes**, `tidy-contexts` drops its embeds from every host, and a restore
does the same (`drop-homeless-embeds`; DEC-487). A named home that is only empty stays, and so
do its embeds. A context that holds only an embed is not blank.

**Focus.** A host with no window of its own to focus takes its embeds', by each home's
focus order (`embeds-focus-order`; DEC-484). The switcher lists an embed's windows
after those the seat has focused in the host.

## The display

### Shown cells

`display-cells` states one monitor's stack, bottom to top: the cell it presents,
the
pinned context's cell, then the shown pad's cell when a pad is shown
(DEC-281). Its keyword arguments let a reader ask about a stack other
than the live one. `shown-cells` joins the stacks of all connected monitors, the
one used last on top. The order between monitors is not one of drawing, since
outputs do not overlap. It decides who owns a window that two shown cells hold
(DEC-522). `presented-cell` is the cell of the context a monitor shows, by
default the focused monitor's: the cell the coming pass presents (DEC-244). A
hidden pad is not in the stack. Its windows are
hidden by the render rule (DEC-094), and its stored plan is stale until
it is shown again. The pinned cell stays in the stack while the pins are
hidden, and gives no tier (DEC-315). Were it left out, `owned-windows`
would reckon it in the presented position, as the owner of its windows.

Every shown cell is replanned on every pass, even an empty one or one that
gives no tier (SPEC-001 § The cell and its plans). `wm-rendered-layers`
records what the last render drew, bottom to top: each layer's cell, its monitor
and the windows it owned. `shown-layers` answers the same list for the display
as it is now. A
pointer path refuses to act when the two differ for the output under the
pointer, by their open windows (DEC-246), so a tier shown or hidden there since
the last render stops it. A change in the order of the monitors alone does not.

### Tiers

A **tier** is one layer of one cell: its tiles or its floats (DEC-270).
`cell-tiers` derives a cell's tiers from `cell-layers`, which answers the
context's `context-shown-layers`, so an output's stack is, with nothing hidden,
bottom to top:

1. the tiles of the context it shows;
2. that context's floats;
3. the pinned context's floats;
4. the shown pad's floats.

A tier's plan is its cell's frame plan restricted to its layer
(`layer-plan`): the stored plan, with a sliding strip and a folding accordion as
last drawn (DEC-329). `target-tiers` composes the same tiers from the stored plans,
for the sizes `arrange` proposes and for the step of render that moves strips
(SPEC-001). Composition, chrome, the raise order and hit-testing walk
the tiers (DEC-256, DEC-260). The tiers are composed when read
(`wm-tiers`) and never stored.

### Hidden tiers

Each tier above the tiles can be hidden and shown again without emptying
it. Commands and the primitives know it by a **tier name**. The tiles have
none, as they cannot be hidden.

| Tier name | Whose floats | Where the flag lives |
|---|---|---|
| `:floats` | the current context's | `floats-shown-p` of each context, so a context keeps its own choice (DEC-317) |
| `:pinned` | the pinned context's | the same slot, of the pinned context |
| `:pad` | the focused output's pad's | `pad-shown-p` of that monitor (§ Pads) |

A new context shows its floats. Floats or pins that are hidden are hidden on
every output (DEC-523). A pad's own `floats-shown-p` is always
true, so it cannot disagree with the pad's flag.

A hidden tier is absent from the display, not marked in a plan (DEC-315).
`context-shown-layers` leaves out `:floating`, and no other function
reads the flag to decide what is drawn. Ownership, drawing, chrome,
hit-testing and focus all read the tiers, so they agree:

- The tier's windows are not owned by its cell. One that a lower tier also
  holds goes back to that tier.
- The render rule hides a window that no tier places (DEC-094).
- The trees, the floating lists and the membership do not change, and the
  cell's stored plan keeps the windows (REQ-038).

The primitives are a query and a setter (DEC-243):

- `(tier-shown-p NAME)` answers for one tier name. For `:pad` it is
  `pad-shown-p`.
- `(setf tier-shown-p)` writes the flag, makes no focus request, and runs
  the departure rules whether or not the value changed. For `:pad` it is
  the setter of `pad-shown-p`.
- `reveal-float` shows the current context's floats when that context
  floats a given window, and writes nothing when they are shown.

They take a tier's name and not a `tier` value, which is one layer of one
cell. Any other name is an error.

The flag is saved across a restart (SPEC-004). `src/commands/tiers.lisp`
holds the commands; `*root-keymap*` binds `toggle-show-tier` for each tier, and `pin`:

- `show-tier`, `hide-tier` and `toggle-show-tier` take a tier name and
  answer whether the tier is then shown. `hide-tier` of a hidden tier does
  nothing. A key binds one with its tier, as `(toggle-show-tier :floats)`
  (DEC-320).
- `pin` and `unpin` (§ Attach, detach and move; DEC-318).

### Ownership

The topmost tier that **holds** a window owns it, however it looks there
(DEC-267; REQ-048). Ownership reads membership, never plans. A higher tier whose
plan is empty still owns the windows it holds. `compose-display` gives
each tier its plan less the windows every higher tier holds. A lower
cell's stored plan keeps its entry for the window (REQ-038), and the
window is drawn once, in the tier that owns it. A tier shows zoom only for
a window it owns. A covered occurrence keeps its marks, which apply again
once it is uncovered.

`owned-windows` answers what a cell owns. For a cell that is not shown, it
reckons the cell where the cell would sit: a pad's cell in the pad
position, replacing any shown pad, and any other cell in the presented position,
each in the stack of its own monitor. Zoom (`show-zoom`) and the focus filter
both read it.
`replan` and `display-plan` (the plan `arrange` would show for a cell now,
unstored, which the `plan` query serves) share one zoom step, `zoomed-plan`.

Zoom is resolved inside each tier before composition (DEC-259; refined by
DEC-271 to DEC-273). A maximised window hides only the other windows of
its own tier. Fullscreen covers every tier of its own output, and `drawn-tiers`
stops there at the first tier whose plan is fullscreen, so no tier above it on
that output draws chrome.

On each output, a cell above the one with the focus shows no zoom
(`above-focus-p`), which would cover
the focused window; its marks and its clients' requests stay, and show once it has the
focus (DEC-273, amended 2026-12-29). On an output without the keyboard, the cell
that would get it is meant, so a fullscreen window stays so while the user works
on another. So a selection, always in the focused cell, is never
beneath a fullscreen window of another. A fullscreen window beneath a focused pin or pad
stays so and hides it: maximise is the zoom that leaves the higher tiers in view.

### Which cell a command acts in

Three resolvers name the cell, and each command site uses exactly one
(DEC-244, DEC-245, DEC-261):

| Subject | Resolver | Answer |
|---|---|---|
| A given window | `showing-cell` | The topmost shown cell that holds the window, by membership, or shows it in an embed (§ Embeds). NIL when no shown cell holds it, and the caller then does nothing. |
| The focus or the selection | `focused-cell` | The cell of the seat's `keyboard-focus` (§ Focus across tiers). |
| The current context's layout | `presented-cell` | The current context's cell on the focused output. |

`showing-cell` never searches every cell and never reads a plan.
`window-cells` lists every cell that holds a window. It is not a resolver. For a
window or a context that is not shown, `cell-with-window` answers the cell of a
context where the window can be drawn, and `landing-cell`, `arrival-cell` and
`entry-cell` the one to enter (§ Where a window lands).

### The dim

While a pad is shown and its tier places a visible window, everything
below the pad's windows is dimmed (DEC-288). The dim is chrome of the pad
tier, not a tier. It is one full-output item for each output that shows a pad,
keyed by `:pad-dim` and the monitor's id, raised
first in the pad tier's stack: above the pinned and current tiers, below
the pad's windows and rings, and below the interaction outlines. It takes
no input, so presses pass through it. Its colour is the style key
`:pad-dim`. The dim follows the fullscreen rule: a tier below that shows a
fullscreen window suppresses it. SPEC-010 § Surfaces and buffers says how it
is drawn.

## Focus across tiers

Each seat keeps one most-recently-used history of occurrences, `(cell .
window)` (DEC-095). The history and the switcher are SPEC-006's
subject. This section states the rules that depend on the display.

- **Covered windows.** `seat-focus-history` for a cell leaves out the
  windows the cell does not own (`owned-windows`). Stale entries stay in
  the stored history. Focus and the layout's active child read the same
  filtered list, so a covered window is neither the focus nor what the
  layout opens.
- **The active cell.** A seat carries a pointer to the shown cell its
  keyboard is in (DEC-261, DEC-270). `active-cell` answers, in order:
  1. the cell a pending gesture's candidate is shown in, unless the
     candidate is minimised there (DEC-264, as amended by SL-041);
  2. the cell the seat last took the focus in;
  3. the presented cell of the seat's output, when that recorded cell is no
     longer shown.
- **Keyboard focus.** `keyboard-focus` answers `(values window cell)`: the
  seat's focus in its active cell. When that cell is an overlay's and has
  no focus of its own, it answers the focus in the cell its own output presents.
  A pin
  or pad the seat focused keeps the keyboard. An overlay the seat did not
  focus leaves it in the base. `focused-window` is the first value.
  `focused-cell` is the second, or the presented cell when there is no
  seat.
- **Focusing a window.** `take-focus` and `user-focus` resolve the window
  to the occurrence that is drawn, through `showing-cell`. They raise it
  in that cell's history and point the seat at that cell (DEC-261).
  Crossing cells ends a pending gesture. `send-focus` and the focus ring
  read the drawn occurrence. `focus-window` focuses a window in place when
  a shown tier holds it. Otherwise it goes to the window's own cell, on its
  output, in the most recently used context of the sequence that holds it, the
  current one first, and shows that context's floats when the window is one
  (DEC-179, DEC-265, DEC-322). When that output is held on another context,
  `*jump-behind-hold*` decides (§ Holding an output). With
  no such context, it shows the hidden pins when they float the window, alone or
  in a floating container, and focuses it there. It refuses an orphan, and a
  window held only by a hidden pad. It never summons a pad. `raise-or-run`, told to
  show pads, does: it opens the window and summons its pad once, with the window
  as target (DEC-398). It hides the pad the keyboard was in only when the window
  raised is on the same output.
- **Suppression** (SL-036, REV-043, DEC-328). A window is suppressed in a
  cell when it, or a container above it, is minimised
  (`suppressed-windows`, `src/model/tree.lisp`). `seat-focus-history` drops
  suppressed windows as well as unowned ones, and the stored history stays
  whole. The readers that do not go through it skip them on their own:
  `summon-target` and `front-float`, `next-tier-window` and `cell-window`.
  `pending-candidate` and `switch-occurrences` keep a suppressed window: they
  resolve through `showing-cell`, so a minimised candidate is previewed
  restored and restored on commit (DEC-357, DEC-358; SPEC-006).
  `departed-cell-p` counts a suppressed window as not live. Minimising the
  last open window of a pad or the pins therefore clears the seat's active
  cell (`forget-active-cell`), and the keyboard returns to the current
  context. No window is restored to fill the gap.
- **Explicit focus restores.** `restore-item` (`src/wm/membership.lisp`) is
  the one operation that opens an item: it clears the mark on the item and
  on each container above it, shows no layer and moves no focus.
  `focus-window` calls it, through `open-and-focus`, on each of its routes
  and then calls `user-focus`. `take-focus` refuses a suppressed window,
  changes nothing and never restores (DEC-328).
- **Container activation.** A press on a container's bar or tab focuses its
  most recently used open window, or nothing when it has none (DEC-331).
  A press that restores the container does the same. A `tabbed` or `overlay`
  container with no open window is folded (SPEC-002) and shows nothing until one
  is open, so a press on its bar also opens the most recently used window in it.
  Reach steps through its windows one by one, as if its bar still showed their
  tabs, and opens the one it ends on. The others stay minimised.
- **Commands.** `minimise` marks the selected items in the focused cell.
  `restore-last` restores and focuses the most recently used suppressed
  window of the focused output's shown cells: the current context's, its hidden
  floats included, the shown pins' and the shown pad's. It orders their
  occurrences
  by the seat's whole history and calls `restore-item` on the one it chooses
  alone (DEC-345, IMP-200). `detach-minimised` detaches every window minimised
  in the focused output's cell of the current context, closing no client; one
  shown there through an embed leaves the embed's home. All three are in
  `src/commands/minimise.lisp` and
  have default keys.
- **A client's request.** `minimize_requested` (`client-minimises`) marks
  the occurrence in the cell that `showing-cell` answers, and nothing else.
  For a window not yet adopted, or one that waits for a claim (§ Window
  claims), it sets `minimize-requested-p`, and the placement marks the new
  occurrence (DEC-336).
- **Switching contexts.** A seat settles on its remembered focus in the
  incoming cell (DEC-095). A seat whose active cell is an overlay's keeps
  its window and its keyboard on the overlay across the switch (DEC-253).
- **Departures.** When the focused window stops being drawn for a seat
  (close, move, pin, unpin, a tier hidden, a pad replaced, or a tier shown
  that takes the window), the seat falls
  back by what is drawn (DEC-263; REQ-050):
  1. the next window it remembers drawn in its active tier;
  2. else its pointer returns to the base of the same output, and it takes the
     first window it remembers drawn there;
  3. else it takes the window the presented cell shows (`cell-window`): an open
     tile first, else the topmost open float as drawn. `remember-fallbacks` adds
     it last in the seat's history, so a window the seat used before still comes
     first when it is shown again (DEC-472);
  4. else, when the context shows no open window, focus is cleared.

  The keyboard follows a window into the base when the base presents it,
  and never into another overlay. The drawn guarantee holds for the primary
  seat. When an output goes, the keyboard goes to the focused one (§ Displays
  come and go), and a switch that previews a window there ends.
- **The departure rules.** Every visibility write, whether it shows or
  hides a tier, and every other completed pad operation (summon, replace,
  send, claimed arrival) runs two rules for every live seat
  against the resulting stack (DEC-284). The macro `with-departures`
  wraps the state change of each setter, and `pad-arrival`. It is
  `capture-departures` before the change and `settle-departures` after.
  A move with an overlay, the pins or a pad, at either end is wrapped too, by
  `with-overlay-departures` (`src/wm/membership.lisp`), around its writes only, so a refusal or `:unchanged`
  settles nothing. `summon-pad` settles before it focuses.
  - **Pointer rule** (`departed-cell-p`). Reset the seat's active-cell
    pointer when its cell left the shown cells, or when it is an overlay
    that owns no live window in the seat's committed history, as the pinned
    cell does while the pins are hidden. This reads membership, not plans.
  - **Preview rule.** Discard a pending gesture, a switch or a reach step,
    when it ended, or when its candidate occurrence or that candidate's
    resolved cell changed or went. A surviving preview is kept. A switch is
    captured even when its candidate does not resolve, so a write ends it; a
    step that does not resolve is not captured and stays pending (DEC-284,
    DEC-363).

  History is kept in both cases. So the current context's floats, shown
  again, have the keyboard back when one of them is still first in the
  seat's history there.
- **Summon.** Summoning a pad focuses, for the issuing seat only, the
  target the caller names, when the pad floats it open (DEC-398). Without one, it
  focuses the most recent live pad window in that seat's committed history
  (DEC-283; REQ-051). A window inside a floating container counts as a plain
  float does, unless it or a container above it is minimised.
  With none, it focuses the pad's **front float**: the top of the order
  `show-floating` computes from the floating list, and of a floating container its
  first open window in tree order. An empty pad makes no
  focus request. Focus goes through `user-focus`, which ends the gesture.
  Summoning the shown pad again requests focus again.

## Pads

A **pad** is a `:pad` overlay context whose name is its identity
(DEC-279). It holds its windows as floats. `ensure-pad` finds the pad of
a name, or creates one (`add-overlay`, then `name-context`).
`check-pad-name` refuses a name that a non-pad context holds, before
anything is written. Pads share the context-name namespace with the
sequence.

### The slot and the flag

Which pad is shown is display state, not a context field (DEC-258). Each monitor
holds `current-pad` (the slot), `pad-shown-p` (the flag) and `pad-summoner`: the
seat, window and cell of the last summon. A pad is
shown on a monitor when it is current there and the flag is set, even when it is
empty or
covered. Only `pads.lisp` writes these fields, except that restore
writes the saved slot and flag and clears the summoner (SPEC-004 § The
restore).

**A pad that travels** (DEC-526) is one application's window: it comes to the
output that summons it. A pad that does not has separate contents on each
output. Two outputs can each show a pad. `bring-pad` is the one place a pad
travels. It moves the pad's floats from its other cells, hides it on every other
output, and sends a claim that waits for it there. It also drops its guests, so
a replugged output takes none of it back. `pad-monitor` answers where a pad is:
the focused output when it shows the pad, else the connected one used last that
does, else the one used last whose cell of it has a window, else the focused
one.

### Primitives

The primitives are setters and a query (DEC-282):

- `summon-pad` makes a pad current on a monitor, by default the focused one,
  shows it, and focuses it by the summon rule. Told to travel, it first brings
  the pad there. It takes an optional target window, and makes one focus request
  and
  one summoner record either way.
- `(setf pad-shown-p)` shows or hides a monitor's current pad. It makes no focus
  request. Hiding keeps the slot and clears the summoner. Showing with no
  current pad is refused.
- `pad-shown-p` and `shown-pad` are the query.

The setters run the departure rules. The queries change nothing.

### Definitions and commands

`src/commands/pads.lisp` holds the pad's config surface and its commands
in `orrery.commands` (DEC-289):

- **Definitions.** `define-pad` records a `pad-definition` (name, match
  predicate, float box, spawn function, and whether it travels: `:travels`, true
  by default) in `*pads*`, replacing any
  definition of the same name. A pad with no definition does not travel. A
  definition needs both a match (`:match`,
  or `:app-id` for the common case) and a spawn (`:spawn`, or `:command`).
  `:app-id` is a string or a list of them, compared ignoring case by
  `window-of-app-p`, which `raise-or-run` uses too.
  It signals, and changes nothing, when either is missing. `*default-pad-box*` is the box when a
  definition gives none: `(1/5 1/5 3/5 3/5)` of the padded area. The user's
  config holds `define-pad` calls and key bindings, and orrery binds none
  (PRD-003).
- **Commands.** Five unbound commands. All but `hide-pad` take a pad
  name:
  - `send-to-pad` sends the selection into the pad as one float
    (`send-to-overlay`), where the pad is when it travels, else on the focused
    output, creating the pad if needed. A refused send creates
    none. It reports `:moved` or `:detached` and never shows or hides a pad.
  - `carry-to-pad` sends as `send-to-pad` does, then summons the pad with the
    window that had the keyboard as target. A container that arrived whole stays
    selected. After a refusal or `:unchanged` it shows nothing (DEC-395).
  - `show-pad` summons the pad. When the pad is empty and has a
    definition, it also launches the definition's spawn under a claim.
    `show-tier` of the pad tier brings a pad that travels too.
  - `hide-pad` takes no argument and hides the shown pad, as
    `(hide-tier :pad)`. It closes nothing.
  - `toggle-show-pad` hides the pad when it is the one shown on the focused
    output, and
    otherwise shows it. A shown pad that is empty and defined, with no
    claim pending, is shown again, which relaunches it (DEC-287).

A move of a window or a whole float with a pad at either end is a pad operation.
The mover runs the departure rules itself, through `with-overlay-departures`, once per
`:moved` or `:detached` outcome. A move into or out of the pins runs them the same
way.

## Window claims

A **window claim** is a one-shot promise about one new window: the first
that a predicate accepts, or, while that window waits, the one that sends the
claim's activation token. The window goes to a named context, in its cell on the
claim's monitor or else its landing cell, and a callback
runs once it is adopted (DEC-287, DEC-451, DEC-453; REQ-052). Claims are
generic: pads and `spawn` (SPEC-001 § Startup and shutdown) use them, and
window rules may later reuse them. `wm-window-claims` holds them oldest first,
at most one per key.

- **Making a claim.** `add-window-claim` takes a key, a predicate and a
  context, and by keyword a box, attributes, a token with its expiry, app ids
  that narrow which windows wait, a callback and a lifetime (10 seconds by
  default). It replaces any claim under the same key. A malformed box, or
  attributes that could not be written to a fresh window, signals and stores
  nothing. `remove-window-claim` drops a claim by key.
  `window-claim-pending-p` is true while a claim waits, or is bound to a
  window it has not finished placing.
- **Placement.** The claim's attributes are written first, so whatever
  placement runs sees the window tagged. With a box, the window is added to the
  claim's cell as a float there: no seat focuses it, and the tree is not edited.
  With none, it is placed in the claim's context as any adopted window is
  (`place-adopted`), and takes the focus only when the cell it enters is the one
  the focused output presents, or has the keyboard. A
  window whose record has no room for the attributes is placed untagged, with a
  warning.
- **Adoption.** `adopt-new-windows` (SPEC-001 § Manage sequence) sweeps
  the claims first. It drops a claim that has expired unmatched, whose
  context is gone, or whose bound window closed. It then decides the waiting
  windows (below). Then, for each new window in no cell:
  1. It takes the claim already bound to the window, else the oldest
     unmatched claim whose predicate accepts it, binds the two, and places the
     window by the claim. A predicate that signals counts as no match, and the
     claim stays pending.
  2. A window no claim accepts waits, when some claim could still take it by
     token.
  3. Any other window is placed in the current context, or in the overlay that has
     the keyboard when it joins a float there (`arrival-cell`, IMP-265): a
     floating container, or a lone float with a split pending. It then takes the
     focus there. A paste follows the same rule. A dialog joins no float.

  A window placed with no box of a claim's opens as a **dialog** when
  `*new-window-floats-p*`, a function of the window, says so. Its default,
  `dialog-p`, is true for a window with a parent (IMP-260). A dialog floats
  (`open-dialog`) in the cell that shows its parent open, the pinned one or the
  shown pad's as readily as the current context's, so that it is above it. With no
  such cell it floats in the context the adoption chose. It is centred on its
  parent where that is in sight, else on the area, and is inside the padded area. It is as
  large as the window's last float, else as its client chose to be, up to the padded area,
  and no smaller than its client takes. With no remembered box it waits for that choice
  (below). When it
  takes the focus it shows the context's floats if they are hidden. A function that
  fails is reported and counts as false; it is asked again after a wait. The parent is asked for once: a later
  `parent` event moves nothing.

  A claim settles when its window is in a context, no longer new and no longer
  waiting. The settled claims are removed first, and each callback then runs
  once, guarded. Binding makes a retried adoption neither insert the window
  twice nor let another window take the claim.
- **Waiting for a token.** A claim with a token makes a new window wait: the
  window is adopted and hidden, in no context, for at most `*activation-wait*`
  (0.5 s). The wait ends sooner when no such claim is left, or by then each will
  have expired or its token will (DEC-458). `wm-holds` lists the waiting windows
  with their deadlines. River reports a window's activation at any time, and it
  is only recorded (`wm-activations`). Each adoption first binds the claims
  whose tokens arrived, then asks the pure `hold-outcome` about each waiting
  window: placed by its claim, placed in the current context untagged, forgotten
  because it closed or something else placed it, or kept. An activation beats a
  deadline that passes in the same sequence. Each wait sets a wake for its
  deadline (SPEC-001 § The wake service); when the wakes are closed, the window is
  placed at once.
- **Waiting for a size.** A window that is to open as a float with no remembered
  box waits in `wm-holds` too, with `:size` for a deadline (IMP-261). River tells
  a client's own size only after orrery proposes 0 by 0, which a waiting window
  gets. Each adoption tries to place it (`place-adopted`), and it is placed once
  the client has reported a size. River follows a size with no manage sequence,
  so `window-sized` asks for one. There is no timeout: river shows nothing of a
  window before its first size. A claim bound to the window settles when it is
  placed.
- **Matching.** A claim matches at adoption, by its predicate, or later, by
  its token, and in no other way. A window whose app-id is
  null never matches the empty string (ASM-006). Re-matching when an
  app-id arrives later is a recorded fallback, not built.
- **A pad's claim** is keyed by the pad when it travels, else by the pad and the
  monitor, so that one that does not travel can wait on two outputs at once.
  `bring-pad` changes a claim's monitor and not its key, so no second instance
  starts. Its match and box come from the
  pad's definition, and its callback is `pad-arrival`. The callback
  focuses the arrival for the summoning seat only when all of these hold:
  the pad is still shown, the seat is live, its keyboard is still on the
  summon's window and cell, the window is attachable, and the pad's cell
  holds it. If the
  spawn fails synchronously, the claim is removed and the error is
  signalled again. Hiding or replacing the pad leaves the claim pending.

## Source boundaries and verification

Nine files hold this spec's L2 core (`orrery.wm`): `src/wm/monitor.lisp` (the
monitors, and what is worked out from their order), `src/wm/context.lisp` (the
context entity, its cells and the sequence),
`src/wm/embeds.lisp` (what an embed resolves to), `src/wm/tiers.lisp` (the
display's readers), `src/wm/departures.lisp` (the departure rules),
`src/wm/pads.lisp` (the pad primitives), `src/wm/tier-visibility.lisp` (showing
and hiding tiers) and `src/wm/membership.lisp` (minimising, joining, leaving
and moving) and `src/wm/displacement.lisp` (`settle-monitors`). The pure half of
the first and last is in `src/model/monitor.lisp` and
`src/model/displacement.lisp` (L1), and the output commands are in
`src/commands/outputs.lisp` (L5). The cross-tier focus readers (`active-cell`,
`keyboard-focus`, `seat-focus-history`, `take-focus`) are in
`src/wm/seat.lisp`, which this spec cites. The pure display functions live in `src/model/display.lisp` (L1):
the `tier` value, `layer-plan`, `compose-display`, `owned-tiers`,
`drawn-tiers` and the tier focus choices. Claims are in
`src/wm/claims.lisp`, the only writer of `wm-window-claims`, `wm-holds` and
`wm-activations` apart from a unit's rollback. Workspaces are in
`src/wm/workspaces.lisp`. The pad definitions and commands are in
`src/commands/pads.lisp` (L5). The tier commands, `send-to-overlay`, `pin` and
`unpin` are in `src/commands/tiers.lisp` (L5).

This spec cites other files without governing them. `src/wm/cell.lisp`,
the WM struct and `adopt-new-windows` in `src/wm/wm.lisp` are SPEC-001's.
`src/wm/seat.lisp` is SPEC-006's. In
`src/commands/commands.lisp`, `with-overlay-focus` and
`keyboard-on-overlay-p` keep the keyboard on an overlay across attach,
detach and move. The dim's item is in `src/model/chrome.lisp` and
`src/wm/wm.lisp` (`tier-chrome`). Restore of roles and pads is in
`src/model/restart-state.lisp` and `src/wm/restore.lisp` (SPEC-004).

| What to check | Evidence |
|---|---|
| Sequence rules, names, switching, close, membership and orphans | `t/context.lisp`, `t/context-headless.lisp`; generated operation sequences in `t/properties.lisp` |
| Embeds: the three questions, commands, drags, focus, making and going | `t/embeds.lisp`; `t/restart-headless.lisp` against river |
| Tiers, composition, ownership and drawn tiers | `t/display.lisp`, `t/tiers.lisp` |
| Hidden tiers: the flag, the filter, the keyboard, the commands, `pin` and `unpin` | `t/tier-visibility.lisp`; `t/restart-headless.lisp` against river |
| Active cell, keyboard focus and the covered-window filter | `t/seat.lisp`, `t/tiers.lisp`, `t/pads.lisp` |
| Whole-float moves: the group, its box, overlaps, history and departures; moves, carries and `unpin` of a group | `t/floating-containers.lisp`, `t/tier-visibility.lisp` |
| Pads: primitives, departures, summon, commands and claims | `t/pads.lisp`, `t/pads-headless.lisp` |
| Claims without a box, waiting windows, tokens and the wake | `t/claims.lisp`; `t/spawn-headless.lisp` against river |
| The dim | `t/chrome.lisp`, `t/chrome-applier.lisp` |
| Workspaces | `t/workspaces.lisp`, `t/workspaces-headless.lisp` |
| Monitors, holds, landing, the output commands and direction | `t/monitor.lisp`, `t/monitor-model.lisp`, `t/outputs.lisp`, `t/direction.lisp` |
| Displays that come and go | `t/displacement-model.lisp`, `t/displacement.lisp`; random sessions in `t/display-properties.lisp`; `t/outputs-headless.lisp` against river |

The context property test runs generated sequences of context and window
operations on a test WM. After every step it checks the sequence rules,
unique names and ids, one current context, history validity and orphan
reachability (DEC-102, DEC-104). Tests supply every shipped default they
read (STD-001).

## Decisions

The decisions this spec draws on. The ones not cited inline above are
listed with their subject.

- Contexts and the sequence: DEC-091, DEC-098, DEC-099, DEC-103, DEC-104,
  DEC-105, DEC-106, DEC-108.
- Membership and moves: DEC-096, DEC-097, DEC-100, DEC-144, DEC-153,
  DEC-180, DEC-183, DEC-187, DEC-190, DEC-210 to DEC-216, DEC-255, DEC-266,
  DEC-268, DEC-269, DEC-318, DEC-319, DEC-351, DEC-393 to DEC-397, DEC-399.
- Embeds: DEC-409, DEC-481 to DEC-485, DEC-487.
- The display: DEC-094, DEC-244 to DEC-246, DEC-252, DEC-254, DEC-256 to
  DEC-260, DEC-267, DEC-270 to DEC-273, DEC-281.
- Hidden tiers: DEC-315, DEC-317, DEC-320, DEC-322.
- Minimising and suppression: DEC-326, DEC-328, DEC-331, DEC-336.
- Focus across tiers: DEC-095, DEC-179, DEC-253, DEC-261, DEC-263 to
  DEC-265, DEC-283, DEC-284, DEC-363, DEC-398, DEC-472.
- Pads and claims: DEC-278, DEC-279, DEC-282, DEC-287 to DEC-289 (DEC-286
  is superseded by DEC-289), DEC-451, DEC-453, DEC-458.
- Monitors and outputs: DEC-517 to DEC-532.
- Across a restart: DEC-285, DEC-290, DEC-295, DEC-296 (SPEC-004).

## Concerns

- **Two places keep the keyboard on an overlay.** `enter-context` skips a
  seat whose active cell is an overlay's. `with-overlay-focus` in
  `src/commands/commands.lisp` restores overlay focus around attach,
  detach and move. A change to one rule must check the other.
- **Restore writes this spec's state directly.** `install-restore` sets
  `wm-monitors`, `wm-contexts` and `wm-overlays` without `add-overlay`. It
  writes each monitor's pad slot and flag, clears its summoner, and drops every
  claim
  (`src/wm/restore.lisp`). Each slot's single-writer claim
  therefore has restore as its one exception. SPEC-004 owns the
  other side of this seam.
- **A window claimed with a box bypasses placement.** `admit-claimed-window`
  adds it to the floating list directly. No `window-arrived`, hint or seat runs.
  That is the point of the box, but any new placement rule (DEC-190) must
  decide whether such claims follow it. A claim without a box is placed
  normally.
- **The departure rule spans four files.** `departed-cell-p` (`departures.lisp`) reads
  the seat's stored history (`seat.lisp`), `owned-windows` and
  `shown-cells` (`tiers.lisp`). `settle-departures` ends gestures
  through `leave-mode` (`mode.lisp`).
- **Not tried on real displays.** The evidence is from headless outputs and pure
  sessions. Cables, docks and sleep are CHR-063's.
- **Limits with several outputs:**
  - A window placed by hand in a host's layout still belongs to its own output,
    so it goes to the end again at each unplugging, until a command names an
    output (DEC-531).
  - A window opened through an embed while its home's output is away belongs to
    the host's cell, so it leaves the embed when that output returns.
  - A window in two contexts, sent to another output in one of them and then
    carried to the other, is in that context's layout on both.
  - A rule set on a layout without tiles is lost once that layout has been host
    to another output's windows.
  - A window on two outputs, with different marks, that are both away: when one
    returns alone, its copy takes the marks the window has on the host, those of
    the first to leave.
  - A client's own request made while its output is away changes the marks in
    cells, not in a saved tree.
  - A window sent away and back within one manage sequence still goes home.
  - Between an output's announcement and its identity (milliseconds), a jump to
    a window behind that output's hold ends the hold at once, or with `:bring`
    moves the window for good. `focus-window` on a window of an output that just
    went does nothing, and `:bring` with nothing connected can be refused as
    "All outputs held" when that is not so.
  - An unknown output identified while none is connected takes the layout, also
    when the remembered one is announced a moment later.
  - Two displays with one description that both change sockets may swap layouts
    (DEC-524). A new description for a connected output is ignored.
  - Changing a pad's `:travels` while it waits for its window (10 s) starts a
    second instance.
  - A move by direction out of the stack of a `master-stack` cannot go down, and
    one that wraps the root needs a second press to cross. `carry-to-output`
    does it in one.
  - A float sent to a held output whose context hides its floats is not
    revealed.

## Open questions

- **Telling float groups apart (QUE-016).** DEC-254 settles that a pad's
  floats and the context's own are shown together. The dim tells them
  apart in practice, but QUE-016's record has not been checked against
  DEC-288.
