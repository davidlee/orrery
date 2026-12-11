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
The word is provisional (`QUE-015` holds the naming question).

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
took, and refuse a tiled window bound for a context that draws only floats.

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
`DEC-256` to `DEC-266`. Each section cites the ones it carries out.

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

### Key tests

- a context switch, a tidy and a swap leave the pinned context where it is
- a workspace list published with a pin in place has no entry for it
- a pinned window that closes leaves the pinned cell and every seat's history
- a pinned window is not an orphan, and the `windows` query names its context
- switching to, swapping or closing the pinned context is refused, and changes
  nothing

<!-- doctrine:section sec-03 -->
## The display

This section carries out `DEC-256`, `DEC-257`, `DEC-259` and `DEC-260`.

### From one plan to a stack of tiers

A **tier** pairs a cell (one context's windows and layout) with the plan drawn
from it. The **display** is a list of tiers, bottom to top. It is a pure value
in a new file, `src/model/display.lisp`:

```lisp
(defstruct tier
  cell    ; opaque here, as in a drag: compared with EQ only
  plan)   ; what this tier draws

(defun compose-display (tiers)
  "TIERS, bottom to top, each plan less the windows a higher tier's plan has.")
```

```mermaid
flowchart LR
  subgraph arrange["ARRANGE, once per manage sequence"]
    b["REPLAN the base cell<br/>rule plan, then its zoom"]
    p["REPLAN the pinned cell<br/>floats only, then its zoom"]
  end
  b -->|stored plan| c["COMPOSE-DISPLAY<br/>drop a window a higher tier has"]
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
still holds.

The higher tier wins by **holding** the window, not by how the window looks
there. If one pin is maximised, the others are hidden under it, and a base
occurrence of one of them stays hidden too. This is the rule focus uses, so the
two cannot disagree.

### Why not one merged plan

`DEC-256` describes a single plan made by joining the tiers' entries. The code
rules that out, and the stack gives the same picture:

- `plan-placement` finds a window's *first* entry, which in a joined plan would
  be the covered one.
- A plan names one tree, one focus history, one floating list and one zoom.
  Bars, active children and layers are looked up through them, so a joined plan
  could answer for one tier only.
- Chrome, strips and drags each need to know which cell an entry came from. A
  tier says so; a joined plan would need that recorded per entry.

### Floats only

The pinned context draws its floats and never its tiles. `plan-inputs` is already
the one place that chooses what a plan is evaluated from, so it chooses the tree
too: the cell's own tree for a context in the sequence, and one constant empty
tree for any other. A tile that reached the pinned cell anyway is then in no
plan, and is hidden as any window without an entry is (`DEC-094`).

The empty tree has to be a single constant object. A drag starts only when the
stored plan is current for its tree, which is tested with `EQ`; a fresh empty
tree on every pass would make a pinned window impossible to drag.

### Zoom

Each tier's zoom is resolved before composition, so a maximised base window
hides the rest of the base tier and the pin stays above it. A maximised pin
covers both.

One corner is accepted: a window that is pinned, still held by the current
context, *and* maximised there leaves the base tier blank, since the base shows
only that window and the pinned tier is drawing it.

### The consumers

| consumer | today | target |
|---|---|---|
| `arrange` | replans one cell | replans each shown cell, then sends sizes and zoom requests for each tier of the display |
| `render` | hides every window its plan omits | shows each tier's windows, then hides every window no tier has |
| `wm-desired-chrome` | one plan's chrome | each tier's chrome, joined; a tier is given the focus, the selection and the swap drag only when they are its own |
| the raise order | one plan's stack, then outlines | each tier's stack, bottom to top, then the outlines once |
| `drag-start-site` | hit-tests one plan | hit-tests the tiers top down, and takes the cell and plan of the tier it hit |
| `press-strip` | drops a press from any cell but the current one | accepts a press from any shown cell |
| `drag-live-in-p` | needs the current cell | needs the drag's cell to be a shown one |
| `showing-cell` | asks the current cell | asks the shown cells, top down |

`shown-cells` answers the cells on display, bottom to top: the current
context's, then the pinned context's. `presented-cell` keeps its meaning, the
current context's cell.

`showing-cell` asks which cell *holds* a window and never reads a plan, as
today. A command runs before the next `arrange`, when the stored plans still
describe the last pass. For the pinned cell, holding means floating in it.

`raise-operations` splits in two: `stack-operations` for one plan's windows and
chrome, and `outline-operations` for the interaction outlines, which lie above
every tier. `raise-operations` stays as the two appended, for one plan.

No drag starts from beneath a fullscreen window: while any tier shows one,
`drag-start-site` answers NIL, which extends today's rule that no drag starts
under a zoom (`QUE-009`).

### Key tests

Pure, over hand-built plans:

- a window in both tiers is kept in the higher and omitted from the lower, with
  its own title bar; a tab bar it shares stays
- tiers that share no window are left as they are
- the raise order puts every pinned window above every base bar, ring and float,
  and the outlines above all

With a WM:

- a window pinned and still in the base gets one size proposal per pass
- a window in neither tier is hidden; a window in either is not
- a pinned window stays drawn across a context switch
- a maximised base window leaves the pin drawn
- a drag begun on a pin moves the pin, and one begun beside it reaches the tile
  beneath

