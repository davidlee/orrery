# PRD-002: orrery glossary: defined terms

<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## 1. Intent

orrery's records are written by many agents over many sessions. Each design
added its own "Defined terms" table (SL-003, SL-004, SL-005), and the tables
drifted. Some words came to mean two things. "Node" meant both a layout-tree
element and river's scene node. "Cell" meant both one context on one output
and one slot of a tab bar. "Active" meant both a container's active child
and a focused window's ring colour. Some things also had two names: padding
and outer gap, focused window and current window.

A reader who meets a term must be able to look up its one meaning. This
glossary is that place. Designs cite it and add to it. They do not redefine
its terms.

## 2. Scope

In scope:

- orrery's own vocabulary: the layout tree, cells and contexts, focus,
  geometry and the plan, chrome, bindings and commands.
- Words that belong to river, Wayland or cairo, where they clash with
  orrery's words. These are listed so that orrery does not reuse them.
- Living records and code must follow the glossary. Living records are
  PRD-001, the ADRs, the concept records (CPT-), open slice designs, and
  docstrings and comments in `src/`.

Out of scope:

- Settled records: accepted decisions (DEC-) and the designs of closed or
  finished slices. They are not reworded. § Superseded usage maps their old
  words to the current terms.
- Identifiers that mirror a protocol, such as river's `set_position`
  request or the `node` slot that holds a `river_node_v1`.
- Plain English. "Zero-area" and `has-area-p` use *area* as a measure, not
  as the defined term.

## 3. Principles

- **One meaning per term.** When a word has two meanings, one of them gets
  a qualifier: *insertion hint* is orrery's, and *size hint* is Wayland's.
  A bare word that has qualified forms (hint, handler, target, strip, item)
  is not a term. Always write the qualified form.
- **Foreign words keep their owners' meanings.** river, Wayland and cairo
  names keep the meaning they have in those systems. orrery picks another
  word for its own concept.
- **Terms name concepts, not representations.** A term says what a thing
  is. It does not say how the code stores it. A *tile* is the rect a rule
  gives a child, whether the code holds it as exact rationals or as
  rounded integers.
- **The glossary leads, and code follows.** When code uses another word for
  a defined concept, the code is renamed. The glossary is not changed to fit
  the code.

## 4. Requirements

This spec carries no functional or quality requirements, so it has no
requirement entities. It is bounded only by the constraints and invariants
below.

Constraints:

- A design that needs a new term adds it to § Terms by revising this spec
  when the slice reconciles. Its own "Defined terms" section lists only the
  terms it adds and cites this spec for the rest.
- A rename that would reword a settled record goes in § Superseded usage.
  The settled record is not edited.

Invariants:

- Each term in § Terms has exactly one meaning.
- No term in § Terms is also a word listed in § Words owned elsewhere.
- Every living record uses each defined term only in its defined meaning.

## 5. Success Measures

- A reader can look up any term from a living record here and find one
  meaning, without reading any slice design.
- New designs' "Defined terms" sections add terms and cite this spec. They
  do not restate or redefine terms that are already here.
- Term collisions are found in design review and settled here, not after
  code is written.

## 6. Behaviour

### Terms

Terms marked † are introduced by SL-005's design, which is not yet locked.
They follow that design and are reconciled when SL-005 closes.

**The layout tree**

| term | meaning |
|---|---|
| window | A client's toplevel that river has announced. It is the unit orrery places. |
| container | An inner element of a layout tree: a rule, params and an ordered list of children. Never "node". |
| child | One membership in a container: an item and its weight. |
| item | What a child holds: a container, a window or an embed. Only in this sense when it is used without a qualifier (compare *chrome item*). |
| leaf | A child whose item is a window or an embed. |
| embed | A leaf that names another context and a monitor, so one cell, and shows that cell's tiles in its place, as one tile (DEC-481, DEC-519). |
| shown tree | A cell's layout tree with each embed replaced by what it shows. It is what the evaluator lays out. It is derived, never stored. |
| sibling | Another child of the same container. |
| weight | A positive rational on a child. Its meaning is relative to its siblings, and the container's rule gives it. |
| layout tree, tree | The root container and everything below it. There is one per cell. It is an immutable value. |
| canonical form | A tree in which no container is empty and no transparent container has exactly one child, except the root (ADR-004 §4). |
| rule | A function, named by a symbol, that places one container's children. Never "layout". |
| params | A container's property list of rule settings, such as `(:ratio 11/20)`. |
| rule traits | Metadata about a rule, stored on its symbol: its axis, its transparency, its rule handlers, its reserve and its child insets. |
| rule handler | A function that a rule names in its traits. It answers one question about one container: move-edge, step, beside or entry. |
| lineage | A window's ancestry in a tree: the list `(window parent … root)`, innermost first. |
| tree position, container position | Where a child goes. A *tree position* names windows. A *container position* names children of one container, and a rule handler returns one. |
| edit target | What a container-level edit names: `:root`, or a window, which stands for the container that holds it. |
| group | To make a new container around windows that are already in the tree. The new container is also called a group. *Wrap* is a group of one window. |
| incumbent | The member of a group whose place the group takes: the group is inserted at its slot, and it becomes one of the group's members (DEC-280). |
| insertion hint | `(target side)`: a pending, one-time request that the next new window go on that side of the target window. It is stored on the cell. |
| arrangement | How the user has grouped and ordered windows: the layout trees of all cells, plus the floating windows. It holds no geometry. |
| layout | What the user sees when rules are applied. User-facing text may say "a tiling layout" for a container under the tile rule. Code and designs say *rule*. |

**Minimising**

| term | meaning |
|---|---|
| minimised | A child (a window or container occurrence) that carries the minimised mark in one context. It shrinks to its bar and keeps its place (DEC-325). The same window can be minimised in one context and open in another. |
| open | A child that is not minimised. |
| suppressed | A window that is minimised, or that lies under a minimised container. It is never a seat's keyboard focus, a container's active content or a zoom subject. It is not the same as hidden: a window behind another tab is hidden, not suppressed (DEC-328). |
| shade | A minimised float. Only its title bar stays, at the same place; the box is kept. |
| fold | A minimised tile whose siblings lie above and below it. A horizontal bar stays in its place, and the open siblings share the height it gave up (DEC-316). |
| shelve | A minimised tile whose siblings lie to its left and right. A vertical bar stays in its place, and the open siblings share the width it gave up (DEC-316, DEC-324). |

**Contexts, outputs and cells**

| term | meaning |
|---|---|
| output | A display as river presents it now. It goes when river removes it. |
| monitor | orrery's lasting record of a display, connected to an output or not. None is forgotten (DEC-524). Texts for the user say *display* or *output* for both. |
| context | A named task grouping of windows. It spans all outputs, with one cell for each monitor. |
| shared context | The first context of the sequence: the one every output shows, unless it is held (DEC-525). |
| held, following | Of an output: *held*, it keeps the context it was held on while the others switch; *following*, it shows the shared context (DEC-517, DEC-525). Not the *held window* of a slide. |
| current context | The context of the sequence that the focused output shows: the shared one, or the one that output is held on. Exactly one context is current. A pinned context's cells are shown above it, but it is never current (DEC-265). |
| used last | Of monitors: first in the WM's one order of use. A focus on a monitor and a switch of context write it; an unplugging does not. |
| focused monitor, focused output | The connected monitor used last. New windows open there, and commands act there. |
| current seat | The seat a command acts for: the seat whose binding fired, otherwise the primary seat (DEC-008). |
| cell | One context on one monitor, connected or not (ADR-005). It holds one layout tree, the floating windows, view state and the latest plan. |
| membership | A window's place in one cell. A window can be in many cells, at most once in each. |
| host, home | Of an embed: the cell whose tree holds it, and the cell it shows. The windows are members of the home alone (DEC-482). *Host* has a second sense, of a monitor: the connected one that has the windows of another that is unplugged. |
| pinned context | A context stored outside the sequence whose floats are drawn above the current context's, in every context (DEC-252), on the output where the window was pinned (DEC-521). A window in it is **pinned**. |
| displacement | The record an emptied cell keeps of its tree and floats when its monitor is unplugged, until they return (DEC-518). It is no membership. |
| guest | A window or an embed in a host's cell that is owed to another monitor, and goes back to it on its return (DEC-531). |
| tier | A cell and one of its plan layers, tiled or floating (DEC-270). Each connected output has a stack of tiers, bottom to top: the tiles of the context it shows, its floats, then the pinned context's floats, then the shown pad's floats. Not the source *layer* (QUE-015). |
| active cell | The shown cell a seat's keyboard is in: where its focus and selection are (DEC-270). |

**Seats and focus**

| term | meaning |
|---|---|
| seat | One keyboard and pointer set (DEC-008). |
| focus history | One per seat: the seat's occurrences (a cell and a window), most recently focused first. Read for one cell, it gives that cell's windows in focus order (DEC-095). |
| focused window | The head of a seat's effective history. There is one per seat. Never "current window" or "current focus". *Current* qualifies only a context, its cells and a seat. |
| pending switch | A seat's window switch in progress: a snapshot of its focus history, which fixes the order of candidates, and a position in it. The window at the position is the *candidate*. Ending the mode by release commits it; any other exit discards it. |
| effective history | A seat's focus history as everything reads it: while a switch is pending, the live stored history with the candidate raised; otherwise the stored history. |
| active child | For each container: the child that holds the most recently focused window inside it. It is derived, never stored (ADR-004 §5). Used without a qualifier, *active* means only this. |
| selection | A marker on a cell's layout, held outside the tree and naming a window (CPT-005). Each has a kind, which fixes its owner, what it stands for and what happens when it stops applying. |
| seat selection | The kind each seat has, one per seat. It stands for one item, its focused window or one of that window's ancestor containers, stored as that item and not as a level (DEC-275). Container-level commands act on it. When it no longer applies, it is the focused window. Unqualified, in command and user text, *the selection* means this. |
| selection's window | The window a selection names. A seat selection applies only while its window is the seat's focus, and it stands for its stored item. |
| anchor | The item a seat selection stores (DEC-275). When the selection covers a run of several siblings, the run extends from its anchor (DEC-251). Not a group's member: that is its *incumbent*. |
| run | The contiguous siblings a seat selection covers: its anchor, and the siblings from it to the run's far end, on either side (DEC-251). A run of one is the anchor alone. Item commands act on a run as one item, and container edits act on the container holding a run of several. Raising the selection drops its run. |

**Geometry and the plan**

| term | meaning |
|---|---|
| area | The rect a tree is laid out in: the usable part of an output. |
| padding | Space inside the area's edge, one integer per side. It can be negative. Never "outer gap". |
| padded area | The area inset by the padding. The root container is laid out in it. |
| tile | The rect a rule gives a child. |
| side | One of `:left`, `:right`, `:top`, `:bottom`. It names a tile's edge, a direction of travel, or the side of an insertion hint. Command names say `up` and `down`. |
| edge | The boundary of a tile on one side. Edge resize moves it. |
| reserve † | Space a rule takes from its container's rect before it lays out the children. |
| inner gap † | The distance between neighbouring border boxes. At 0 they share one border. There is none between a bar and what lies below it, or between an accordion's strips and its open child. |
| nested gap † | The inner gap between the children of a container other than the root, when the style sets one. |
| border box † | An item's tile, inset by its share of the inner gap. |
| inset box † | The border box, inset by its reserved bands. A bar and its window share it. |
| window rect † | The inset box, less any bar, container borders and inner border in it. It is the size orrery proposes to the client. |
| placement | A rect and a visibility flag, with any bar request and container lines. |
| plan | The evaluator's result for one cell: its window entries, container entries and ordered bar list (DEC-035, DEC-230). The one a cell stores is its *target plan*. |
| target plan | The plan a cell stores: where everything rests. Time plays no part in it (DEC-329). |
| frame plan | The plan of what is drawn and hit now: the target plan, with its tiles, containers and their bars shifted to where a sliding scrolling strip was last drawn, and with the children of a folding accordion between their old and new heights. Floats do not shift. It is never stored in the cell (DEC-329). |
| slide | The eased movement of a scrolling strip (a cell whose root has the rule `run-h`) from where it was last drawn to its place in the target plan, after its camera changes. |
| held window | The window that the first frame of a slide draws where it already was: the first in the new target plan's focus history that is a visible tile both there and in the plan last drawn (DEC-337). |
| window entry | A window's entry in the plan: its placement. |
| container entry † | A container's entry in the plan: its rect, whether it is visible, and its active child. |
| fresh plan | A plan that is evaluated when a command runs. It is not stored, and nothing is sent to river. |

**Chrome**

| term | meaning |
|---|---|
| chrome | What orrery draws itself: window rings, borders, shadows, shared tab bars, titles, folded strips and outlines. |
| ring † | One band around an inset box: a width, a focused colour and an unfocused colour. |
| reserved ring † | A ring that takes space from the window. An unreserved ring takes none and is drawn over the gap. |
| inner border † | The border inside an inset box, in line with the outline of the bar. |
| outer border † | The border just outside an inset box, inside the rings. |
| container border † | The line inside the edge of a nested container's inset box, drawn under its bars. |
| ring strip † | One of the four screen surfaces that draw a shown item's rings. A strip has an empty input region. |
| tab bar † | The shared bar drawn for a visible `tabbed` container, in its published reserve. |
| Title bar | A bar paired with an open tiled window or accordion child. |
| Folded strip | An accordion child's bar while its subtree is hidden. A press on the strip opens that child. |
| tab † | One segment of a tab bar. There is one tab for each child. |
| chrome item † | One surface's worth of chrome, as a value: a key, an origin, a size and a picture. |
| origin † | Where a chrome item sits: at an offset from a window, or at a position on the screen. |
| picture † | What a chrome item shows: a list of drawing steps, each a fill, a text, a glyph or a shape. |
| live chrome, desired chrome † | The chrome items that are on screen now, and the chrome items the frame plan asks for. |
| selection outline | The drawn marker of a seat selection that is a container: four strips inside its container entry's rect (DEC-077). |

**Classification**

| term | meaning |
|---|---|
| classifier | A function of a window, registered under a name, that says what state the window is in. Config defines it (DEC-491). |
| classification | A classifier's name with the value it answered for one window, such as `state` with `"blocked"`. It is derived in each manage sequence and never saved. |
| source | Of a classification: what decided the value, as the classifier says it, such as an attribute's key (DEC-495). |
| subject | What a bar or a tab stands for: a window or a container. |
| rise | What a classified entry of the style does when it applies to the containers that hold a matching window as well as to the window. An entry rises only when it says so (DEC-492). |

**Bindings, commands and appliers**

| term | meaning |
|---|---|
| command | A named function that a key binding, the user at the REPL, or an external program can invoke. Never "action". |
| key binding | A key, identified by its keysym and modifier bits (DEC-003), mapped to a binding target. |
| binding target | What a key binding invokes: a command or a keymap (DEC-004). |
| keymap | A table of key bindings. The *active keymap* is the one a seat's keys are looked up in now. |
| mode | A non-root active keymap. A seat is in at most one mode, and every way out returns it to the root keymap. |
| exit rule | How a mode ends by itself: *one-shot* (after one command or one unbound key), *sticky* (never by itself), or *on release* of named modifiers. Each keymap has one. |
| cancel key | A key added to every mode that has cancel keys on, which leaves the mode. The defaults are Escape and Ctrl+g, plus any modifiers the mode's exit rule holds. |
| passthrough mode | A sticky mode with no cancel keys that eats nothing, so every key it does not bind reaches the focused window. |
| operation | One change to external state, as data. A pure decision produces it, and an applier carries it out (ADR-003). Examples: a river request for a window, a binding to create or destroy, a chrome item to update. |
| applier | The thin code, in L2, that turns operations into protocol requests (ADR-003). |

**External control**

| term | meaning |
|---|---|
| command table | The registry of every command and query an external program can call: each entry's name, kind, typed parameters and docstring. `defcommand` and `defquery` add to it. |
| query | An entry in the command table that returns items about WM state and changes nothing, such as `contexts`. |
| request | One JSON line a client sends to the control socket. Its `cmd` key names a command or a query: the wire does not distinguish the two kinds. |
| actor | Whose act a change was, as the event stream says: the user, an agent, an application or the system. A caller on the control socket declares its own; nothing checks it. One publication has one actor, and the user outranks the others. Not an *origin*, which is where a chrome item sits. |
| reply | One JSON line the control socket returns: `ok` with a value, or `err` with an error name and a message. |
| attribute | A key with a value, a string or a list of strings, that a caller writes onto a window or a context. Orrery keeps the record, serves it in queries and events, matches it in a designator, and saves it across a restart. What a key means belongs to its asserter. |
| designator | An argument that names a context or a window: `@id`; for a context, also a position or a name; for a window, also `KEY=VALUE`, an attribute only that window has, or `process=PID`, the window that process runs in. It is parsed on the socket thread and resolved on the WM thread. |
| asserter | The party that writes an attribute and keeps it true: orrery, the user, or an application's side. A key's prefix names it, as `NAME/key`; a key with no prefix is orrery's own. This is a convention: orrery does not identify a writer (DEC-490). |
| link | The fact that a window shows one of an application's things, such as a session, a frame or a browser window. It is an attribute under the application's prefix. The application's side makes it, keeps it true and clears it (DEC-496). |
| handshake | The way an application's side finds its own window once, so that it can write a link: by its process, by a token given at launch, or by a marker. |
| marker | A prefix that an application writes in its own title for a handshake. Only the application's own side reads it. A title is never a standing source of identity (DEC-497). |
| refusal | A command's statement that it did not do what was asked, made with `refuse` before it changes anything. The client gets `refused`. |

**The WM process**

| term | meaning |
|---|---|
| layer | One of the six levels of orrery's source, L0 to L5 (ADR-003). Each layer is one package. Code may use its own layer and the layers below it, never a layer above. |
| facade | The `orrery` package. It re-exports the REPL API from the layers and has no code of its own. |
| WM thread | The one thread that owns all WM state. It runs every event handler and every manage and render sequence. |
| mailbox | The queue through which other threads reach the WM thread. ADR-002 lists everything that threads share. |
| wake service | The thread through which orrery wakes itself: it asks river for a manage sequence at each deadline set, and for each frame of a slide or an accordion's fold. It sleeps while nothing is due (DEC-453). |
| message | A function posted to the mailbox. The WM thread runs it in the next manage sequence. Never "item" (compare *item*, *chrome item*). Not to be confused with an *on-screen message*. |
| on-screen message | One line of text that orrery shows itself for a few seconds, when no notification can say it (DEC-514). In code, `show-message`. |
| gate | The lock through which other threads send to river. The WM thread closes it before it destroys its proxies. After that, nothing is sent. |
| containment point | A place that catches a failure, reports it, and lets the WM go on: the next message, the next step, or the next event. |

### Words owned elsewhere

Each of these words keeps its owner's meaning, and orrery uses a different
word for its own concept.

| word | owner's meaning | orrery's word |
|---|---|---|
| node | river's scene node (`river_node_v1`) | container |
| frame | a display frame in Wayland, and river's render sequence | container entry |
| context (cairo) | a cairo drawing context | written "cairo context" |
| size hint | a client's size constraints in Wayland | none |
| `decoration_hint` | river's decoration request | none |
| event handler | a method that handles a protocol event | rule handler, for orrery's |
| eat | river's: discard a key that matches no binding instead of sending it to the focused window (`ensure_next_key_eaten`) | the same word, in river's meaning only |
| manage sequence, render sequence | river's protocol windows, from `manage_start` to `manage_finish` and from `render_start` to `render_finish` | the same words, in river's meaning only |

### Superseded usage

Settled records use these older words. Read them as the current term.

| older word | where | current term |
|---|---|---|
| node | ADR-004 before SL-003 | container |
| current window | DEC-027 | focused window |
| outer gap | DEC-036 | padding |
| current focus | DEC-008 | focused window |
| action | DEC-003 | command |
| wrap (as the edit that makes containers) | SL-004 scope, before DEC-026 | group (wrap is a group of one) |
| reserved strip, frame, anchor (of a chrome item), active and inactive colour | SL-005 drafts | reserve, container entry, origin, focused and unfocused colour |
| tile (as exact rationals) | SL-003 design | tile (precision not part of the term) |

### Changing the glossary

- **A new term.** A slice design defines it in its "Defined terms" section.
  At reconcile, the term is added here by a revision.
- **A collision.** Whoever finds it records a ruling here. Living records and
  code are then brought into line. A code rename that is too large to do then
  is filed as a backlog item.

## 7. Verification

This spec is checked by review, not by tests. Design review checks each
design's "Defined terms" section against § Terms: the section must add terms
and must not redefine them. Reconcile adds the terms a slice introduced and
removes the † marks when SL-005 closes. A periodic sweep of the living
records and `src/` for the words in § Words owned elsewhere and § Superseded
usage finds drift. Each hit is fixed or filed as a backlog item.

## 8. Open Questions

None open. OQ-1 (is an *action* the same as a *command*?) was settled
by the user on 2026-12-04: yes, and the word is *command*.
<!-- Number bare: OQ-1, OQ-2, … (glossary § reference forms). -->
