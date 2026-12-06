<!-- doctrine:section sec-01 -->
## Overview

A *context* is a named place for one task's windows. Exactly one context is
current, and only its windows are shown. A window can be in several contexts
at once. This slice builds contexts on today's single output.

ADR-005 fixes the model: a *cell* is one context on one output and owns one
layout tree. Until now the WM has held exactly one cell. After this slice it
holds a list of contexts, and each context owns one cell.

What changes:

- The WM holds contexts, not a cell. `current-cell` stays the only way code
  finds a cell (DEC-091, DEC-093).
- Contexts form a *sequence* that the user steps along. The last context in
  it is always empty, so there is always somewhere new to go, and there is no
  "create" command (DEC-099).
- A window is in a context when it is a leaf of that context's tree. *Attach*,
  *detach* and *move* change that. A window in no context is an *orphan*:
  alive, hidden, and brought back by one command (DEC-096, DEC-098).
- Render hides every live window that the current plan does not mention.
  Nothing stores whether a window is visible (DEC-094).
- A seat's focus history becomes one list of *occurrences*. An occurrence is
  one window in one cell. Every narrower history is a filter over that list
  (DEC-095).

```mermaid
flowchart TB
  subgraph L2["L2: WM layer"]
    WM["wm<br/>contexts: MRU list, first is current"]
    Ctx["context<br/>id, name, ordinal, policy, cell"]
    Cell["cell<br/>tree, plan, hint"]
    Seat["seat<br/>history: occurrences (cell, window)"]
    Render["render<br/>plan + live windows"]
  end
  subgraph L1["L1: model layer (pure)"]
    Tidy["tidy-sequence<br/>trailing empty, collect empties"]
    Hist["history filters<br/>history-in, history-windows, history-drop"]
    Ops["render-operations<br/>hides windows outside the plan"]
  end
  WM --> Ctx --> Cell
  WM --> Seat
  WM -->|"after every context operation"| Tidy
  Seat -->|"filtered by the current cell"| Hist
  Hist -->|"active children, focus"| Cell
  Cell -->|"stored plan"| Render
  Render --> Ops
```

Two lists order the same contexts, and they answer different questions:

| order | answers | held as |
|---|---|---|
| most recently used (MRU) | which context is current; `last-context`; later, a picker's order | the WM's list itself |
| sequence | `next-context`, `previous-context`, a position such as 3 | each context's `ordinal`, sorted on demand |

<!-- doctrine:section sec-02 -->
## Boundaries and sequencing

### Scope

In scope: the context struct and its operations in `src/wm/`; the pure
sequence rules, the occurrence history and the hide rule in `src/model/`; the
commands and default keys in `src/commands/`; tests.

Not in scope, with where each goes:

- More than one output, grafting and restore: IMP-004. This slice keeps one
  cell per context. IMP-004 replaces that slot with a collection keyed by an
  output key, and puts the focused output on the context (DEC-093).
- Borrow, tags and views of several contexts (PRD-001 OQ-1): IDE-013.
- History traversal across contexts, by application or by output: IMP-049.
  The history built here already holds what those commands need.
- A picker, text entry, and choosing by key a window that is not shown: these
  wait on the control interface (QUE-002).
- Insertion steered by SL-008's selection: IDE-011. A context where orphans
  land automatically: IDE-012.
- Reordering contexts in the sequence; context persistence across restarts
  (PRD-001 OQ-3).
- Floating windows, scratchpads, pinned windows, window rules.

### Sequencing

This design is written against the code as it will be when this slice's
implementation starts:

| slice | state | what this design relies on |
|---|---|---|
| SL-007 | landed | `*new-window-policy*`; the property suite stepped through real entry points on a test WM (`step-wm` in `t/properties.lisp`) |
| SL-008 | built, in audit | the seat's selection and `seat-stored-history`, compared with `eq` (DEC-083) |
| SL-009 | design locked, not built | the WM's minter and its one namespace (DEC-085); `make-cell` requires `:minter` and stamps its root; lookup without a registry (DEC-086); a tab bar's key is its container's id (DEC-088) |

SL-009's code lands before this slice's. It gives the WM a default cell in
an `initialize-instance :after` method; this slice replaces that method's
body (§ Contexts and the sequence). If SL-009's implementation departs from
its locked design in one of the rows above, this design is revisited before
its plan is executed.

<!-- doctrine:section sec-03 -->
## Contexts and the sequence

### Current behaviour

The WM has one slot, `cell`, and `current-cell` returns it. Nothing else
names a cell.

### The context

A context is a mutable struct in the WM layer (L2), in a new file
`src/wm/context.lisp` (DEC-091).

```lisp
(defstruct (context (:constructor make-context (id ordinal cell)))
  "A context: a place for one task's windows."
  (id nil :read-only t)         ; minted by the WM's minter (SL-009, DEC-085)
  (ordinal 0 :read-only t)      ; its place in the sequence; set once
  (name nil)                    ; nil, or a string no other context has
  (new-window-policy nil)       ; nil: use *new-window-policy* (DEC-097)
  (visited-p nil)               ; true once it has been current; never reset
  (cell nil :read-only t))      ; its one cell (DEC-093)
```

| slot | written by | read by |
|---|---|---|
| `id` | the constructor | nothing in this slice; it exists for later consumers (DEC-086 adds a lookup when one arrives) |
| `ordinal` | the constructor: 1 + the largest ordinal in the WM, or 1 | `context-sequence` |
| `name` | `name-context` | `find-context` |
| `new-window-policy` | the REPL or init code only, with `setf` | `context-policy` |
| `visited-p` | construction of the WM's first context; `enter-context` | `last-context` (§ Commands) |
| `cell` | the constructor | `current-cell`, and each context operation |

`context-policy (context)` returns the slot, or `*new-window-policy*` when
the slot is nil. It is the one reader of the policy.

A context is *blank* when it has no name and its cell's tree has no window.
`context-blank-p` is the only test the sequence rules need.

### The WM's list

The WM's `cell` slot becomes `contexts`: a list of contexts, most recently
used first. The first is the current context.

| function | returns |
|---|---|
| `current-context (&optional wm)` | the first of the list; guarded by `check-wm-thread`, as `current-cell` is today |
| `current-cell (&optional wm)` | the current context's cell; still the only way code finds a cell to show |
| `context-sequence (wm)` | the contexts sorted by `ordinal`, as a new list |
| `find-context (wm designator)` | the context in the WM's list that a designator names, or nil |

A *designator* is a context, a string (the context with that name) or a
positive integer (a 1-based position in the sequence). Positions are read
when the call is made: they shift when a context ahead is collected.

`find-context` only ever returns a member of the WM's list. A context object
is looked up in the list by identity, like any other designator. Lisp code
can keep a context after it was removed or collected; that object names
nothing, and `find-context` returns nil for it. Its cell may still hold
windows that have since closed, so it must never become current again.

The WM keeps no second list and no index. A closed context takes its cell
with it (DEC-091).

### The sequence rules

Two rules hold after every operation that writes contexts (DEC-099, DEC-104):

1. The last context in the sequence is blank.
2. No other blank context exists, unless it is current.

One pure function in the model layer (L1) decides what the rules require. It
knows nothing about contexts: it takes any list, the current item and the
blank test.

```lisp
(defun tidy-sequence (sequence current blank-p)
  "Two values: the items of SEQUENCE to keep, in order, and whether a new
blank item must follow them. An item goes when BLANK-P accepts it and it is
neither last nor CURRENT. A new one is needed unless the last kept item is
blank."
  (let ((kept (loop for (item . rest) on sequence
                    unless (and rest
                                (not (eq item current))
                                (funcall blank-p item))
                      collect item)))
    (values kept
            (not (and kept (funcall blank-p (first (last kept))))))))
```

`tidy-contexts (wm)` applies the answer in L2: it removes the contexts that
were not kept from the WM's list, then adds a context when one is needed. A
new context goes to the back of the most-recently-used list and takes the
next ordinal, so it is last in both orders.

A removed context is blank, so it has no window, no history entry, no
insertion hint and no chrome. Removing it from the list is the whole
operation.

Examples, with the sequence in order, `*` on the current context and `·` for
a blank one:

| before | event | after |
|---|---|---|
| `mail* ·` | `next-context` | `mail ·*` (the blank one is last: kept) |
| `mail ·*` | a window opens | `mail 2* ·` (rule 1 adds a context) |
| `mail 2* ·` | its window closes; `previous-context` | `mail* ·` (rule 2 removes the middle one) |
| `mail* ·` | `(switch-context "web")` | `mail web* ·` (the last one is named; rule 1 adds a context) |
| `mail web* ·` | `previous-context`, with "web" still empty | `mail* web ·` (a named context is not blank: kept) |

### Construction

SL-009 gives the WM an `initialize-instance :after` method that makes a
default cell. This slice replaces its body. The `:cell` initarg stays, for
the test fixture: when given, the method wraps that cell in the first
context. It calls `initialize-contexts`, which makes the first context with
`add-context` (wrapping that cell, or a new one from the WM's minter), marks it
visited, and calls `tidy-contexts` to add the trailing context (C-45). A WM therefore satisfies both rules
from its first moment, and `current-context` is never nil.

### Operations on contexts

Each is an L2 function that takes the WM and a context, and ends by calling
`tidy-contexts`.

**Precondition: the context is in the WM's list.** Each operation here and in
§ Memberships checks it first, through one shared check, and signals an error
otherwise. The check is not a convenience: `mru-raise` puts an absent item at
the front, so without it a switch to a removed context would restore that
context and its stale cell. The commands never trip the error, because they
resolve every context through `find-context` and stop with a warning on nil.

**`enter-context (wm context)`** is the one way a context becomes current. It
is internal to `context.lisp`:

1. Raise the context in the WM's list (`mru-raise`, § Focus history) and mark
   it visited.
2. Settle each seat on the incoming cell: drop its pending switch, then raise
   the seat's most recent history entry in that cell, if it has one.

**`switch-to-context (wm context)`.** Does nothing when the context is
current. Otherwise `enter-context`, then tidy.

A switch sends no request and touches no window. The next manage sequence
plans the new current cell and sends the focus; the next render shows and
hides windows (§ Visibility).

**`name-context (wm context name)`.** `name` is a non-empty string, or nil to
remove the name. A name another context holds is refused with a warning. The
context's own name changes nothing. Naming the trailing context makes it
non-blank, so rule 1 adds a new trailing context.

**`remove-context (wm context)`.** Refused with a warning for the last
context in the sequence, which is always blank (DEC-098, DEC-099). Otherwise:

1. Count the windows that are in this context's cell and in no other.
2. Remove the context from the WM's list.
3. Drop the context's history entries from every seat (§ Focus history).
4. When the removed context was current, `enter-context` on the context now
   first in the list. It becomes current and is marked visited.
5. Tidy.
6. When the count is above zero, warn with it: those windows are now orphans
   (§ Memberships).

No client window is closed.

Removing a name with nil is allowed (DEC-108). An empty context whose name
was removed is blank, so a switch away lets tidy collect it like any other
blank one.

### Visited contexts

A new context joins the back of the WM's list without having been current, so
the list's order alone cannot tell "used before" from "never used".
`visited-p` records it. `last-context` (§ Commands) reads it, so that it
never enters a context the user has not been in. The slot is written once per
context and never cleared, so it cannot drift.

Two operations make a context current: a switch, and the removal of the
current context, which promotes the next one. Both go through
`enter-context`, so both mark it. A context the user reached only because
the current one was closed has been current and is visited.

<!-- doctrine:section sec-04 -->
## Visibility

### Current behaviour

`render-operations (plan size-of focused)` in `src/model/plan.lisp` emits
`:show` and `:position`, or `:hide`, for each window the plan mentions. It
emits nothing for a window the plan does not mention. With one cell every
adopted window is in the plan, so that was enough.

### Target behaviour

A live window can now be absent from the current plan: it is only in another
context, or it is an orphan. Render hides it (DEC-094).

```lisp
(defun render-operations (plan live size-of focused)
  "Operations that put PLAN on screen: in plan order, :show and :position for
a visible window, :hide for a hidden one; then :hide for each window of LIVE
that PLAN does not mention; then (:top FOCUSED) when FOCUSED has a visible
entry."
  (let ((focused-placement (plan-placement plan focused)))
    (append (loop for (window . placement) in (plan-windows plan)
                  append (window-render-operations window placement size-of))
            (loop for window in live
                  unless (plan-placement plan window)
                    collect (list :hide window))
            (when (and focused-placement
                       (placement-visible-p focused-placement))
              (list (list :top focused))))))
```

`render` in `src/wm/wm.lisp` passes as `live` the WM's windows that are
adopted and not closed. A window river announced after the last manage
sequence is not adopted yet and gets no request until it is.

`live` decides one thing: which windows outside the plan are hidden. It does
not filter the plan. A window the plan mentions gets the requests its entry
asks for, whether or not it is in `live`. That is safe because of a
precondition render already depends on (REQ-031): when a manage sequence
ends, the stored plan names only windows whose proxies are live.

- Reap empties the stored plan of every cell before it destroys a proxy
  (§ The manage sequence and window lifecycle), so the precondition holds for
  hidden cells as well as the current one.
- A window river closes between a manage sequence and its render is still in
  the plan and is marked closed. Its proxy is not destroyed until the next
  reap, and river ignores every request but `destroy` on a closed window. It
  gets its plan requests and no extra `hide`.

Consequences:

- Nothing stores whether a window is visible. A context switch, a detach and
  a context removal all rely on this one rule.
- A window in the current plan is never hidden by the rule, so a window
  shared by the outgoing and incoming contexts stays shown.
- Each render sends one redundant `hide` per live window outside the plan.
  river treats `hide` on a hidden window as a flag write.
- Everything shown must have a plan entry. Floating windows meet this
  already: ADR-004 §7 merges them into the plan.

### Chrome

Chrome (focus rings, tab bars, the selection outline) needs no change.
`wm-desired-chrome` already derives it from the current cell's stored plan,
and `chrome-operations` reconciles that against what is live, matching items
by key. After a switch the desired set comes from the incoming cell:

| chrome | key | on a switch |
|---|---|---|
| a ring strip of a window only the outgoing cell shows | the window and an edge | destroyed |
| a ring strip of a window only the incoming cell shows | the window and an edge | created |
| a ring strip of a window both cells show | the window and an edge: the same key in both | kept; redrawn only when its size or colours differ |
| a tab bar | its container's id (DEC-088), which belongs to one cell | the outgoing cell's destroyed, the incoming cell's created |
| the selection outline | one per seat | gone: the selection does not apply in the incoming cell (§ Focus history) |

This churn is the main cost against REQ-023, which bounds a context switch at
50 ms at the 95th percentile. § Verification measures orrery's share of it
(DEC-107).

### Governance

ADR-004 §6 says the applier reads the stored plan only. After this slice it
reads the stored plan and the list of live windows; the plan stays the only
source of geometry. The ADR is revised at reconcile (§ Code impact).

<!-- doctrine:section sec-05 -->
## Focus history

### Current behaviour

Each seat holds one list of windows, most recently used first. Its first
window is the seat's focus. The plan reads the list to choose each
container's active child. `history-raise` and `history-remove` in
`src/model/focus-history.lisp` are the two pure operations.

With several cells this breaks: focusing a shared window in one context would
change the active child in another.

### Occurrences

An *occurrence* is one window in one cell. Each seat's history becomes one
list of occurrences, most recently used first (DEC-095). The model layer
treats the cell as an opaque value.

An occurrence is the cons `(cell . window)`. Two occurrences are the same
when `equal` says so. Cells, windows and contexts are structs, and `equal`
compares structs by identity, so this means "the same cell and the same
window".

Example. One seat, two contexts A and B, and a terminal attached to both:

| reading | value |
|---|---|
| stored history, most recent first | `(B . terminal) (A . editor) (B . browser) (A . terminal)` |
| windows in A | `editor terminal`: the focus in A is the editor |
| windows in B | `terminal browser`: the focus in B is the terminal |

Raising an entry keeps the order of the others, so each cell's order is
exactly what a separate list per cell would hold. The one list also keeps the
order between cells, which later traversal commands need (IMP-049).

### Model layer (L1)

One comparison serves every most-recently-used list: `equal`. The WM's list
of contexts, a seat's occurrences and a pending switch's snapshot all use the
same function.

In `src/model/lists.lisp`:

| function | returns |
|---|---|
| `mru-raise (list item)` | a new list with `item` first and nowhere else; always a new list, even when `item` was already first |

`mru-raise` replaces `history-raise`. `history-remove` goes: its callers use
`history-drop`.

In `src/model/focus-history.lisp`:

| function | returns |
|---|---|
| `occurrence (cell window)` | the occurrence; `occurrence-cell` and `occurrence-window` read it |
| `history-in (history cell)` | the occurrences of `cell`, in order |
| `history-windows (history cell)` | the windows of those occurrences, in order |
| `history-append (history occurrence)` | `history` itself when it holds the occurrence; otherwise a new list with it last |
| `history-drop (history predicate)` | a new list without the occurrences `predicate` accepts |

The pending switch (`src/model/switch.lisp`, DEC-058) keeps its shape: a
snapshot and a position. Its entries become occurrences, and its three
comparisons change from `eq` to `equal`. One function is added:
`switch-drop (switch predicate)`, which applies `switch-forget` to each
snapshot entry the predicate accepts. `effective-history` is unchanged in
meaning: the stored list with the switch's candidate raised.

**Departure in the letter (DEC-106).** DEC-095's consequence says the L1
operations "take a test or key". They take none: the comparison is fixed to
`equal`, which is right for every item kind today. The purpose (one set of
functions for windows, occurrences and contexts) is met with less code. A
later list whose items need another comparison adds a `test` keyword that
defaults to `equal`; no existing caller changes.

### Seat (L2)

The seat does not know which cell is current. Each reader that depends on it
takes the cell as an argument, and passes it to L1 unread.

| function | change |
|---|---|
| `seat-stored-history (seat)` | unchanged: the stored list, now of occurrences. SL-008 compares it with `eq` (DEC-083) |
| `seat-history (seat)` | new: the stored list with a pending switch's candidate raised |
| `seat-focus-history (seat cell)` | the windows of `cell` in `seat-history`; what the plan and the commands read |
| `seat-focus (seat cell)` | the first of those, or nil |
| `previous-window (seat cell)` | the second, or nil |
| `focus-window (seat cell window)` | raises that occurrence in the stored list |
| `remember-window (seat cell window)` | appends that occurrence when absent; used by an attach to a context that is not current |
| `forget-occurrences (wm predicate)` | replaces `forget-window`: for every seat, `history-drop` on the stored list and `switch-drop` on a pending switch |

`forget-occurrences` has three callers, each with its own predicate:

| caller | drops the occurrences |
|---|---|
| reap | of the closed windows, in every cell |
| detach | equal to (that cell, that window) |
| remove a context | of that context's cell |

Focus fallback needs no code. When the focused window leaves a cell, the
seat's focus there is the next entry in that cell.

**Callers gain an argument.** Every caller of `seat-focus`,
`seat-focus-history`, `previous-window` and `focus-window` now passes a cell.
In `src/` that is about 15 sites, each already holding `current-cell`. In
`t/` it is about 115 sites; a test with a seat and no WM passes any object as
the cell, because the seat does not read it.

### The switcher

`switch-window` starts the pending switch over the current cell's
occurrences: `(start-switch (history-in (seat-history seat) (current-cell)))`.
It cycles within the current context only.

`leave-mode` with `:commit` stores `(seat-history seat)`: the full list with
one occurrence raised (DEC-104). Today it stores the list the plan reads,
which would now be a filtered list of windows and would discard every other
context's entries.

A context switch drops the pending switch (§ Contexts and the sequence). The
seat stays in its mode. Leaving it later commits nothing.

### The selection

SL-008's selection is valid only when the seat's focus, the cell's tree and
the seat's stored history are the ones it was made under, each compared with
`eq`. This slice changes none of that code.

- After a switch the tree is another cell's tree, so the selection does not
  apply there.
- On return, the switch has raised the returning cell's top entry.
  `mru-raise` always makes a new list, so the stored history is a new object
  and the selection is void. This is why `mru-raise` must not return its
  argument.
- Any other write to the seat's history voids the selection too: an attach to
  another context, or a window closing in a hidden context (DEC-104).

### Telling river

`send-focus` today sends `focus_window` when a seat's focus is a window that
differs from the one last sent. A nil focus sends nothing, so river would
leave the keyboard with a window of the context just left.

Target: `send-focus` compares `(seat-focus seat (current-cell wm))` with
`sent-focus`. When they differ it sends `focus_window` for a window, or
river's `clear_focus` request for nil, and records the new value. A seat that
has never had a focus has nil in both, so nothing is sent.

### Limits kept

- An attach or an adoption gives an occurrence to one seat. Another seat
  gains one when it first focuses the window. This is today's multi-seat
  limit, unchanged.
- The plan is evaluated from the primary seat's history (`plan-inputs`). A
  focus change on another seat does not change which child a container shows.
  So when a binding on a second seat attaches a window into a tabbed or
  overlay container, that seat focuses the window but the container keeps
  showing the primary seat's active child. REQ-007's "visible and focused" is
  therefore met for the primary seat only. This is the same limit every focus
  move on a second seat has today; this slice neither adds nor removes it.
- With one output, a cell and a context identify each other. IMP-004 adds the
  output to the cell's identity; the occurrence already names the cell, so
  the history needs no change then.

<!-- doctrine:section sec-06 -->
## Memberships

### What a membership is

A window is in a context when it is a leaf of that context's cell's tree
(DEC-096). There is no join table. `tree-insert` already returns the tree
unchanged when the window is present, so a window is in a cell at most once
by construction (ADR-005).

Two derived readers, both in `src/wm/context.lisp`:

| function | returns |
|---|---|
| `window-contexts (wm window)` | the contexts whose cell holds the window |
| `orphans (wm)` | the WM's windows that are adopted, not closed, and in no context |

A window river has announced but orrery has not yet adopted is not an orphan.

```mermaid
stateDiagram-v2
  [*] --> Announced: river announces the window
  Announced --> Member: manage adopts it into the current context
  Member --> Member: attach to another context, detach from one of several
  Member --> Orphan: detach from its only context, or that context is removed
  Orphan --> Member: attach, attach-orphans
  Member --> [*]: river reports it closed, reap
  Orphan --> [*]: river reports it closed, reap
```

The diagram shows one window. *Member* means "in one or more contexts". An
orphan is alive and hidden (§ Visibility). orrery never closes a client to
leave a state.

### Current behaviour

`adopt-window (wm window)` inserts a new window into the one cell and focuses
it on the primary seat. Its position comes from `policy-position`, given
`*new-window-policy*`, the seat's focus and the cell's insertion hint.

### The three operations

Each is an L2 function with every input explicit. The commands (§ Commands)
gather the defaults.

**`attach-to-context (wm seat window context)`** and `place-in-context`
below replace `adopt-window`.

When the window is not attachable: warn, change nothing and return nil. A
window is *attachable* when it is in the WM's list of windows, adopted (not
marked new) and not marked closed. Otherwise return what `place-in-context`
returns.

**`place-in-context (wm seat window context)`** is internal to
`context.lisp`. It does the placement, with no eligibility check:

1. Signal an error when the context is not in the WM's list (the shared
   precondition, § Contexts and the sequence).
2. When the window is already in the context's cell: change nothing and
   return nil. The insertion hint is not taken.
3. Insert the window into the cell's tree at
   `(policy-position (context-policy context) (seat-focus seat cell) (take-hint cell))`.
   The three inputs are gathered for the target cell (DEC-097): the anchor is
   the seat's focus in that cell, and the hint is that cell's.
4. With a seat: when the context is current, `focus-window` (REQ-007: an
   attached window is focused). Otherwise `remember-window`, so the window is
   the least recent entry in that cell and does not take the focus there.
5. Tidy, and return true.

The eligibility check is the one gate through which a command's window
enters a tree. Adoption is the only other caller of `place-in-context`. A
command can name a window in three transitional states, and none is
attachable:

| state | how a command can name it | why it is refused |
|---|---|---|
| announced, not adopted | river registers the window before `manage`, and commands run while the mailbox drains, before adoption | adoption must place it in the current context first; an earlier attach would leave it in two contexts after adoption |
| closed, not reaped | river's `closed` event arrives before the next reap | it is leaving every cell |
| reaped | Lisp code kept the object | its proxies are destroyed |

`orphans` applies the same tests, and one predicate, `attachable-p (wm
window)`, serves both.

**Adoption.** `adopt-new-windows` takes each window marked new, in order:

1. When the window is in no cell: `place-in-context` with the primary seat
   and the current context.
2. Send `set_tiled` and `use_ssd`, as today.
3. Clear `new-p`.

The mark is cleared last, as today. Placement can fail: a context's policy
set from the REPL to an unsupported value makes `policy-position` signal. The
window then stays marked new, the `skip-event` restart keeps the WM running,
and the next manage sequence resumes the adoption. Resuming after a partial
failure is safe. Step 1 skips placement for a window already in a cell, so
the window lands in exactly one context even if the current context changed
in between; when the failure came after the insertion, the resumed adoption
does not give it the focus. The two requests in step 2 are idempotent. While it stays marked
new, the window is not attachable and not an orphan.

Commands and adoption share the placement, so any later placement policy
serves both.

**`detach-from-context (wm window context)`.**

1. When the window is not attachable: warn and change nothing. Reap removes a
   closed window from every cell. When the window is not in the context's
   cell: change nothing.
2. `cell-remove-windows` on the cell: this removes the leaf, clears the
   stored plan, and clears the hint when the window was its target.
3. `forget-occurrences` for (that cell, that window). Each seat's focus there
   falls to its next entry.
4. When the window is now an orphan, warn.
5. Tidy.

**`move-to-context (wm seat window destination source)`.**

Every check runs before either cell changes:

1. `source` and `destination` the same: change nothing (DEC-104). Attach then
   detach would otherwise remove the window.
2. The window not attachable: warn and change nothing.
3. The window not in `source`: warn and change nothing.
4. When the window is already in `destination`, detach it from `source`.
   Otherwise attach it to `destination`, then detach it from `source`.

After the checks, the attach cannot be refused, so the move never detaches a
window it failed to attach, and the window is never in no context. When the
attach signals (an unsupported policy on the destination), the detach does
not run and the window stays in the source. The move
decides from these checks, not from the attach's return value: nil from
`attach-to-context` means either "refused" or "already present".

Each step tidies, and the two sequence rules hold between the steps as well
as after them.

### Orphans

A window in no context is an orphan. Nothing marks it: `orphans` computes the
list. Two events create orphans: a detach from a window's only context, and
the removal of a context (DEC-098). Each logs a warning, which is the only
report; orrery has no notification surface.

`attach-orphans` attaches every orphan to the current context. It discharges
PRD-001's invariant that every window is reachable "in some context, as a
scratchpad, or by an explicit 'show orphaned windows' command". Coverage of
that invariant is recorded at audit; property invariant 1 (§ Verification) is
its verifier.

### Where state lives

A window in two contexts has two occurrences. State that can differ between
them must not sit on the window (DEC-100; ADR-005 § Negative).

| state | lives on | why |
|---|---|---|
| weight in its container | the `child` in that cell's tree | differs per context |
| focus order | the seats' occurrence history | differs per context |
| visibility | nothing: derived at render | § Visibility |
| insertion hint | the cell | one per cell (DEC-025) |
| proxy, node, width, height, title, app id, `new-p`, `closed-p`, id | the window struct | what river reports about the client, and what orrery needs to talk to it |

This slice adds no slot to the window or to the `child`. A later feature that
adds state says which side it is on. When floating windows arrive, a
membership widens to "a leaf or a floating entry of the cell", and
`window-contexts`, `orphans` and reap must follow.

A shared window's `width` and `height` stay on the window: they are what the
client last reported. A switch proposes the incoming cell's size, and the
client resizes (DEC-101).

<!-- doctrine:section sec-07 -->
## The manage sequence and window lifecycle

### Current behaviour

`manage` in `src/wm/wm.lisp` runs: the mailbox, reap, adopt, three reconcile
steps, the removal of dead seats, arrange, send-focus. Reap removes a closed
window from the one cell. Commands run while the mailbox drains (DEC-009).

### Target order

```mermaid
flowchart TB
  M["mailbox<br/>commands run here; each context operation tidies"]
  R["reap closed windows<br/>every context's cell, every seat's history"]
  A["adopt new windows<br/>attach to the current context"]
  T["tidy contexts"]
  Rec["reconcile bindings and seats"]
  Arr["arrange<br/>plan the current cell only"]
  F["send-focus<br/>focus_window or clear_focus"]
  M --> R --> A --> T --> Rec --> Arr --> F
```

The order is DEC-101's. Two points need the prose:

- **Tidy runs in two places.** Each context operation tidies before it
  returns, so two commands in one mailbox batch each see a valid sequence.
  The case that needs it: two `(switch-context "new-name")` calls in one
  batch must not both take the same trailing context (DEC-104). Manage also
  tidies after reap and adopt, because reap can empty a context without going
  through a context operation.
- **Only the current cell is planned.** A hidden cell keeps its tree. Its
  stored plan is stale until the cell is current again, and nothing reads it
  meanwhile.

### Reap

`reap-closed-windows`, in order (DEC-101; fulfils IMP-025):

1. Destroy each closed window's chrome, as today.
2. `cell-remove-windows` on every context's cell. The cells are read from the
   WM's contexts; there is no list of cells.
3. `forget-occurrences` for the closed windows.
4. Destroy each window's node and window proxies.
5. Drop the windows from the WM's list.

Today the proxies go before the seats forget the window. The new order
removes every reference before the proxies go.

A context whose last window closed is blank unless it is named. The tidy that
follows collects it in the same manage sequence, unless it is current.

### A context switch, end to end

```mermaid
sequenceDiagram
  participant K as key press
  participant W as WM (manage)
  participant S as seat
  participant R as river
  K->>W: mailbox runs next-context
  W->>W: raise the context in the list
  W->>S: drop pending switch, raise the incoming cell's top entry
  W->>W: tidy
  W->>W: arrange: plan the incoming cell
  W->>R: propose a size for each of its windows
  W->>R: focus_window, or clear_focus for an empty context
  R->>W: render start
  W->>R: show and position the plan's windows
  W->>R: hide every other live window
  W->>R: chrome: destroy the outgoing cell's, create the incoming cell's
```

The switch itself is the first three WM steps. Everything after them is the
ordinary manage and render work, reading `current-cell`.

### Invariants and boundary conditions

- `current-context` is never nil: a WM is built with one context and the last
  one cannot be removed.
- The current context changes only in `switch-to-context` and
  `remove-context`, both through `enter-context`, which marks it visited.
- Every history entry names a cell of a live context and a leaf of its tree.
  Three events remove a leaf or a cell: reap, detach and context removal.
  Each calls `forget-occurrences`.
- An empty current context has no focus on any seat: `send-focus` clears
  river's focus, and render hides every live window.

<!-- doctrine:section sec-08 -->
## Commands

Commands live in `src/commands/commands.lisp`, the top layer (L5). They
gather inputs and call the L2 operations; they decide nothing (ADR-003).

### Functions with arguments

For the REPL, an init file, or a lambda bound to a key (DEC-103). A `context`
argument is a designator (§ Contexts and the sequence), resolved with
`find-context`. A designator that names no context of this WM is a warning
and nothing changes, except where the table says otherwise. That includes a
context object kept from before it was removed or collected. A `window`
argument that is not attachable (§ Memberships) is likewise a warning.

| function | does |
|---|---|
| `switch-context (designator)` | switches to that context. A string no context has names the trailing context, then switches to it: this is how a named context is created (DEC-099) |
| `rename-context (name &optional context)` | `name-context`; `context` defaults to the current one |
| `close-context (&optional context)` | `remove-context`; defaults to the current one |
| `attach-window (&optional window context)` | `attach-to-context` with the current seat; defaults: the focused window, the current context |
| `detach-window (&optional window context)` | `detach-from-context`; same defaults |
| `move-window (&optional window destination source)` | `move-to-context`; `destination` and `source` default to the current context |

`(attach-window window)` with an explicit window brings a window from another
context into the current one. This is REQ-007's "attach from another
context". Choosing that window by key needs a picker, which waits on the
control interface (QUE-002).

There is no create command. A context comes into use when the user enters the
trailing one, pushes a window into it, or switches to a new name.

### Commands of no arguments

Bound by default (DEC-103). *Adjacent* means the context before or after the
current one in the sequence; at either end there is none, and the command
does nothing.

| command | does | default key |
|---|---|---|
| `previous-context`, `next-context` | switch to the adjacent context | `Super+Prior`, `Super+Next` |
| `move-to-previous-context`, `move-to-next-context` | move the focused window to the adjacent context; the user stays | `Super+Shift+Prior`, `Super+Shift+Next` |
| `attach-to-previous-context`, `attach-to-next-context` | attach the focused window to the adjacent context as well | `Super+Ctrl+Prior`, `Super+Ctrl+Next` |
| `last-context` | switch to the most recently used other context that has been visited; nothing when there is none | `Super+grave` |
| `detach-window` | detach the focused window from the current context | `Super+Ctrl+d` |
| `attach-orphans` | attach every orphan to the current context | `Super+Ctrl+o` |
| `close-context` | remove the current context | `Super+Ctrl+Shift+q` |

The six adjacent commands share one helper, `adjacent-context (direction)`,
built on the existing `neighbour` list function without wrapping.

`move-to-next-context` from the last context that has windows fills the
trailing context, and rule 1 adds a new one. This is how a window gets a
context of its own.

`last-context` takes the first visited context after the current one in the
WM's list. A context that was collected is gone from the list and cannot be
returned to (DEC-104). A context that was never current is skipped: after
start-up, with one context in use and the blank trailing one behind it,
`last-context` does nothing.

`focus-next`, `focus-previous`, `swap-next` and `swap-previous` lose their
default keys to the context commands and stay as commands. After the run, the
user bound them to Super+n / Super+p and Super+Shift+n / Super+Shift+p
(932aa28a).

### Existing commands

Every command that reads the seat's focus passes `(current-cell)`. Most go
through `focused-window`, which changes in one place. `switch-window` starts
its pending switch over the current cell's occurrences (§ Focus history).

### A name with two meanings in history

SL-007 renamed the tree edit `move-window` to `reorder-window`, which is
internal to `src/model/tree.lisp`. The `move-window` here is a new command
that moves a window between contexts. Nothing collides, but a reader of the
repository's history meets both.

<!-- doctrine:section sec-09 -->
## Verification

### The layering stays

ADR-003 said to reassess the strict functional core when contexts start,
because whole-WM tests were not possible without a request seam. That seam
now exists: `requests-sent` in `t/fixtures/requests.lisp` records the river
requests a step would send, and `make-test-wm` builds a WM with no
compositor. The trigger is discharged and the layering stays (DEC-102).

### Four tiers

| tier | runs on | covers |
|---|---|---|
| 1. L1 unit | pure values | `mru-raise`, the history functions, `switch-drop`, `tidy-sequence`, `render-operations` |
| 2. WM-level | a hand-built WM with recorded requests | each context operation, reap across cells, `clear_focus`, the manage order |
| 3. Property suite | the same WM, stepped through real entry points | eight invariants after every step |
| 4. Headless river | a real compositor | only what no other tier can show |

Tests are pure where the decision is pure. Tier 4 stays small.

### Tier 1: key cases

- `mru-raise` returns a new list when the item is already first.
- Raising an occurrence in one cell leaves every other cell's order unchanged.
- `history-windows` gives one cell's windows and ignores the rest.
- `history-append` leaves a present occurrence where it is.
- `history-drop` removes by window, by cell, and by one occurrence.
- `switch-drop` keeps the candidate when another entry goes, and gives nil
  when the snapshot empties.
- `tidy-sequence`: keeps a blank last item; removes a blank middle item;
  keeps a blank current item; asks for a new item when the last is not blank;
  asks for one for the empty sequence.
- `render-operations` hides a live window outside the plan and never one
  inside it; it emits no `:hide` for a window outside both the plan and the
  live list; a plan entry gets its own operations whether or not it is live.

### Tier 2: key cases

Contexts:

- A new WM has one current context, and it is blank.
- Switching away and back restores the tree and the focus (REQ-008).
- `switch-context` with an unknown name names the trailing context and adds a
  new trailing one.
- Two `switch-context` calls with new names in one mailbox batch make two
  contexts (DEC-104).
- A blank context left behind is collected; a named empty one is kept.
- `last-context` returns to the previous context; a collected context cannot
  be returned to.
- `last-context` on a new WM with one context in use does nothing. Separately:
  it skips a context that a push filled but the user never entered.
- A context made current by closing the current one is visited: start in A,
  push a window into B without entering it, close A so B is current, switch
  to C; `last-context` returns to B.
- A context object kept across `close-context` names nothing afterwards:
  `switch-context` on it warns and the list is unchanged. The same for one
  kept across automatic collection. The L2 operation given such a context
  signals an error.
- A taken name is refused with a warning; a context's own name changes
  nothing.
- A nil name removes the name; an empty context so unnamed is collected after
  a switch away (DEC-108).
- Removing a context orphans the windows only it held and warns with their
  number; removing the trailing context is refused.

Memberships:

- `attach-window` with an explicit window from another context attaches it to
  the current one and focuses it (REQ-007).
- An attach to another context leaves the focus there unchanged, uses that
  cell's hint and that cell's focus as the anchor, and honours the context's
  own policy.
- An attach of a window already present changes nothing and keeps the hint.
- A detach moves the focus to the next window in that cell; a detach from a
  window's only context warns.
- `move-window` with the same source and destination changes nothing; a
  window not in the source is a warning and nothing is attached.
- `attach-orphans` leaves no orphan.
- `attach-window` with a window kept across its reap warns; no tree, history
  or plan gains it, and a following manage and render send no request for it.
- `attach-window`, in the mailbox batch of the manage sequence that follows
  river's `closed` event for that window, warns and attaches nothing.
- `attach-window` to a hidden context, in the mailbox batch of the manage
  sequence that follows river's announcement of that window, warns and
  attaches nothing. Adoption in the same sequence puts the window in the
  current context only.
- `move-window` and `detach-window`, on a window river has closed but reap
  has not removed, warn and leave both cells unchanged; reap then removes it.
- `move-window` to a destination that already holds the window detaches it
  from the source only.
- A failed adoption is retried. With the current context's policy set to an
  unsupported value, a window is announced and manage signals during
  adoption: the window stays marked new and in no cell. After the policy is
  corrected, the next manage sequence adopts it into the current context
  once and clears the mark.
- Two seats, an overlay container showing window A for the primary seat: an
  attach of B by the second seat focuses B on that seat, and the container
  still shows A (the limit stated in § Focus history).

Lifecycle and focus:

- Reap removes a closed window from every cell and every seat's history, and
  destroys its proxies last.
- After a manage sequence that reaped a window shared by two contexts, no
  cell's stored plan names it (REQ-031, for hidden cells too).
- A context emptied by reap is collected in the same manage sequence.
- Entering an empty context sends `clear_focus` once.
- Render shows a window shared by both contexts and hides the windows only
  the outgoing context holds.
- Committing a window switch keeps every other context's history entries.
- A selection is void after a switch away and back.
- **A to B to A with a shared window** that has a different size and a
  different focus order in each context. The expected arrangements are
  written by hand, not read from a stored plan (DEC-104). Property invariant
  8 passes when render faithfully applies the wrong cell's plan; this test is
  what catches that.

### Tier 3: the property suite

The suite extends SL-007's stepped test WM in `t/properties.lisp`. Its steps
grow from tree edits to a random sequence of: open a window, close one,
attach, detach, move, switch (by position, by name, next, previous, last),
rename, remove a context, attach-orphans. Each step runs through the real
entry point, then one manage sequence and one render, with requests recorded.
Steps name windows and contexts by index, drawn when the step is taken, as
the existing steps do. The context steps run in `take-world-step`/`run-world`,
beside `step-wm`: they need real windows announced and closed through river's
handlers (C-263).

After every step:

1. Every live window is in some cell or in `orphans`; after
   `attach-orphans`, `orphans` is empty.
2. No window is twice in one cell.
3. Exactly one context is current.
4. The last context is blank, and no other blank context exists unless it is
   current.
5. Every history entry names a live context's cell and a leaf of its tree.
6. Names are unique among named contexts, and ids are unique.
7. No close or destroy request is sent for a window river did not report
   closed.
8. After a render, the windows sent `show` are exactly the plan's visible
   entries, and every other live window was sent `hide`.

PRD-001 §7 puts the randomized checks "against headless river". This design
runs them on the stepped WM, which takes thousands of sequences where
headless river takes tens (DEC-104). The PRD wording is revised at reconcile.

ADR-005 § Negative warns that state sorted wrongly between the window and the
occurrence is a quiet bug. The property suite cannot see it. The table in
§ Memberships is the rule review applies, and the A to B to A test is its one
directed check.

### Tier 4: headless river

- A real switch hides the outgoing windows and shows the incoming ones.
- After a switch to an empty context, typed keys reach no client.
- **REQ-023 timing**, for a context switch at about 20 windows in 4
  contexts, with chrome on. The bound is 50 ms at the 95th percentile.

  REQ-023 measures from the key press to the visible result. Neither end can
  be read directly: the test's key injection starts a process and waits 100
  ms before the key, and the existing request record marks a request before
  it is sent and carries no time. The measurement is therefore defined as:

  | end | observation |
  |---|---|
  | start | the time orrery receives river's `pressed` event for the `next-context` binding |
  | finish | the time the `render_finish` request has been sent for the first render sequence after that event in which the windows sent `show` are exactly the incoming context's windows, and the outgoing context's other windows are sent `hide` |

  Every render sends `show` for each visible plan entry and `hide` for every
  other live window (§ Visibility), so "a render with a show or hide" would
  match any render. The expected sets come from the test's own record of
  which windows it put in each context, not from a stored plan. A render that
  does not match is not a finish: when no render matches within one second,
  the sample fails, and a failed sample fails the test.

  The headless harness gains these two timestamps. The interval is orrery's
  share of the latency. It leaves out river's input handling before the event
  and river's frame after `render_finish`, so it is a lower bound on REQ-023's
  interval. This slice claims that share only (DEC-107): the evidence record
  says the result is a lower bound and does not verify REQ-023.

  **Negative controls.** Each must make the test fail:

  - A command that sleeps 60 ms before it switches reports a time over the
    bound. A harness that cannot see that delay proves nothing.
  - A `next-context` that does nothing gives no matching render, so it
    yields no sample at all.

  The result is unmeasured today. A result over the bound goes back to the
  user; it is not tuned silently.

  REQ-023 also names the focus move. This slice does not change the focus
  move's path and makes no timing claim for it. IMP-050 owns the rest of
  REQ-023: the focus move with this harness, and the key-to-visible
  measurement for both commands (DEC-107).

### By hand: one-step switches (REQ-022)

REQ-022 requires that a switch appears in one step, with no frame showing a
partly applied arrangement. No test can see an intermediate frame: a final
snapshot of visibility passes whatever happened before it. PRD-001 §7
verifies REQ-022 by hand.

The design gives the reason to expect it: every `show`, `hide` and position
of a switch is sent inside one render sequence, which river applies as one
step. The check: the author switches between two contexts with different
arrangements, with and without a shared window, with chrome on, and looks for
an overlapping or gapped frame. The result is recorded as evidence at audit.

### Fixtures and standing rules

- `make-test-wm` keeps `:tree`, `:plan` and `:focus`, which now describe the
  first context. It gains one way to build several contexts from literals.
  Per STD-003 this is one helper in `t/fixtures/wm.lisp`, not one per test
  file.
- A test with a seat and no WM passes any object as the cell.
- No test reads the default keymap or a default variable value (STD-001): a
  test that depends on `*new-window-policy*` binds it.
- Tests state behaviour, not shape (STD-002): none asserts the cons shape of
  an occurrence or the slots of a context.
- POL-001: zero warnings. POL-002: the slice ends with the
  default-perturbation run green.

<!-- doctrine:section sec-10 -->
## Code impact and governance

### Paths and intended changes

| path | change |
|---|---|
| `src/model/lists.lisp` | add `mru-raise` and `tidy-sequence` |
| `src/model/focus-history.lisp` | occurrences; `history-in`, `history-windows`, `history-append`, `history-drop`; `history-raise` and `history-remove` go |
| `src/model/switch.lisp` | compare entries with `equal`; add `switch-drop` |
| `src/model/plan.lisp` | `render-operations` takes the live windows and hides those outside the plan |
| `src/wm/context.lisp` (new) | the context struct; the WM's readers; `tidy-contexts`; switch, name, remove; attach, detach, move; `window-contexts`, `orphans` |
| `src/wm/wm.lisp` | the `contexts` slot replaces `cell`; the `initialize-instance :after` body; `current-cell`; reap over every cell; adoption through `place-in-context`, `new-p` cleared last; tidy in `manage`; the cell passed to the seat readers; `render` passes the live windows. `adopt-window` goes |
| `src/wm/seat.lisp` | the readers take a cell; `seat-history`, `remember-window`, `forget-occurrences`; `send-focus` sends `clear_focus`. `forget-window` goes |
| `src/wm/mode.lisp` | `leave-mode :commit` stores `seat-history` |
| `src/commands/commands.lisp` | the context commands and default keys; existing commands pass the cell |
| `src/packages.lisp` | exports for the three layers and the user package |
| `orrery.asd` | `wm/context` after `wm/seat`; the new test file |
| `t/` | a new context test file; `t/fixtures/wm.lisp`; the stepped WM and the context invariants in `t/properties.lisp`; the existing seat, focus-history, switch, plan, command, mode and headless tests follow the changed signatures |
| `README.md` | the context commands and their keys |

`src/wm/context.lisp` loads after `seat.lisp` because it uses seats.
`current-cell`, `current-context`, `context-sequence` and `find-context` are
defined in `context.lisp`. `wm.lisp` calls them forward, as it calls the seat
functions, and reads no context slot (POL-001; C-302, C-310).

### Coupling

- The seat no longer answers "what is focused" alone: the caller supplies the
  cell. The seat stays ignorant of contexts and of the WM.
- The model layer learns no new type. `tidy-sequence` and `mru-raise` work on
  any list; the history treats a cell as an opaque value.
- `context.lisp` is the only file that writes the WM's list of contexts.
  `cell.lisp` is unchanged, and its writers stay the only writers of a tree,
  a plan and a hint.
- The commands layer calls L2 operations and `find-context`; it does not read
  context slots other than through them.

### Governance that binds this design

| source | how it binds |
|---|---|
| ADR-005 | the model: contexts × outputs, one tree per cell, a window in many cells, one current context read through one accessor |
| ADR-004 §5, §6 | focus memory is derived from history; the applier reads the stored plan. §6 is revised (below) |
| ADR-003 | decisions are pure in L1; L2 applies them. Its revisit trigger is discharged (DEC-102) |
| ADR-002 | contexts are WM-thread state; `current-context` is guarded like `current-cell` |
| PRD-001 | REQ-006, REQ-007, REQ-008, REQ-022, REQ-023; the invariants: every window reachable, no client closed unasked, one context current |
| SPEC-001 | REQ-031: when a manage sequence ends, the stored plan names only windows whose proxies are live |
| POL-001, POL-002 | zero warnings; the default-perturbation run green at the slice's end |
| STD-001, STD-002, STD-003 | tests supply their config, state behaviour, and share fixtures |
| SL-009's decisions | DEC-085 (one minter), DEC-086 (no registry), DEC-088 (a bar's key is its container's id) |

RFC-001 (open) is evidence, not a rule. Its recommendations 1 to 3 are
answered by DEC-100, DEC-091 and DEC-096; borrow, part of recommendation 3,
is deferred (IDE-013).

### Decisions this design implements

| decision | one line |
|---|---|
| DEC-091 | a context is an L2 struct; the WM holds one most-recently-used list |
| DEC-093 | one cell per context until IMP-004 |
| DEC-094 | render hides every live window outside the plan |
| DEC-095 | one occurrence history per seat; narrower histories are filters |
| DEC-096 | a membership is a leaf; attach, detach, move; orphans are derived |
| DEC-097 | placement inputs are gathered per target cell; a context may override the policy |
| DEC-098 | removing a context orphans its sole members |
| DEC-099 | the sequence, the blank trailing context, collection, optional names |
| DEC-100 | per-occurrence state lives in the cell |
| DEC-101 | reap across every cell; the manage order |
| DEC-102 | the four test tiers and eight invariants |
| DEC-103 | the commands and default keys |
| DEC-104 | tidy after every context operation; the commit raises one occurrence; `move-window`'s arguments; the suite runs on the stepped WM |
| DEC-105 | `last-context` goes only to a context that has been visited |
| DEC-106 | every most-recently-used list compares with `equal`; no test argument until a list needs one |
| DEC-107 | the timing check claims orrery's share of REQ-023 only; IMP-050 owns the rest |
| DEC-108 | a nil name removes a context's name |

DEC-104 amends DEC-096, DEC-097, DEC-099, DEC-101, DEC-102 and DEC-103: read
it with them. DEC-106 amends DEC-095's consequence on the L1 operations.

### Revisions at reconcile

This design changes the meaning of text in accepted documents. Each is
revised when the slice is reconciled, not before:

- ADR-004 §6: the applier reads the plan and the live window list (DEC-094).
- ADR-003 § Negative: the sentence on whole-WM simulation tests (DEC-102).
- PRD-001: OQ-2 is answered (DEC-098). REQ-006: "create", and "returns to the
  context current before the last switch" gains "if it still exists"
  (DEC-099, DEC-104) and "and was visited" (DEC-105). REQ-007: "from another context" (DEC-103, DEC-104).
  §7: "against headless river" (DEC-104).
- REQ-031: "the stored plan" becomes every cell's stored plan.
- REQ-007: its "visible and focused" holds for the primary seat (§ Focus
  history, limits kept).
- DEC-008's note and SPEC-002's glossary entry "focus history: one per seat"
  (DEC-095).
- SPEC-001, SPEC-002, CPT-001: wording that says there is one cell today.
- RFC-001 recommendation 1: DEC-100's wording.

### What stays open

- PRD-001 OQ-1 (borrow, tags, views of several contexts): IDE-013.
- The picker and the pull form of attach by key: QUE-002.
- REQ-023 with chrome churn is unmeasured (§ Verification). This slice
  claims orrery's share only; the focus move and the key-to-visible
  measurement are IMP-050 (DEC-107).

