# SPEC-006: Input: seats, focus and key bindings

<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

A **seat** is one user's keyboard and pointer, as river reports it. This
spec states how orrery turns a seat's input into work: how keys and buttons
are named and bound, how a seat enters and leaves a mode, how it remembers
and sends its focus, how the window switcher and reach preview a choice, and how a
pointer drag runs.

It is a component of the WM process (SPEC-001), which owns the manage
sequence and the mailbox. Contexts and the display (SPEC-003) decide which
cell has a seat's keyboard and which windows a cell owns. The arrangement
engine (SPEC-002) supplies the plans a pointer is tested against, the tree
edits a drag applies, and the selection. The extension API (SPEC-005)
covers `bind`, `bind-keys`, `unbind` and `defkeymap` as config surface.
PRD-001 gives the product intent in REQ-004 (key bindings). PRD-002 defines
the terms.

```
REPL / config ── bind, bind-keys, unbind, defkeymap ──▶ keymap variables
                                                             │ seat-active-keymap
river ◀── create / destroy / watch / eat ── reconcile, every manage
  │
  ├─ pressed ────────▶ run-target ──▶ enter a mode, or run a command
  ├─ ate_unbound_key ▶ unbound-key ───────┐
  ├─ modifiers_update ▶ modifiers-changed ┴▶ leave-mode ──▶ root
  ├─ window_interaction ▶ click-focus ──▶ focus history
  └─ op_delta, op_release ▶ drag-step, drag-finish
                                                  │
river ◀── focus_window / clear_focus ── send-focus, after every focus write
```

## Keys, buttons and wheels

A **designator** is a key, a button or a wheel. A `key` is a keysym and modifier
bits. A `button` is a Linux pointer button code and modifier bits. A `wheel` is
the side scrolled towards and modifier bits; a touchpad's scroll counts as a
wheel. They are separate types, so a key never equals a button (DEC-113). Designators
compare with `equalp`: two strings that resolve to the same keysym and bits
are the same key (DEC-003).

`parse-key` reads a string such as `"Super+Shift+q"` or `"Super+MouseLeft"`,
and passes a designator through (DEC-012):

- Modifier, button and wheel names match in any case. Keysym names are
  case-sensitive.
- The last token is tried as a button or wheel name first, then as a keysym.
- With Shift, a letter's keysym becomes lower case and the Shift bit stays,
  because river matches the base-level keysym first. Orrery does not know
  the layout, so it cannot do this for a shifted symbol. `Super+exclam` and
  `Super+Shift+1` both name that key.

Anything else signals `invalid-key` with the text, the token and a reason
(REQ-063). `key-string` prints a designator in a fixed modifier order that
`parse-key` reads back, unless a button code or modifier bit has no name.

libxkbcommon translates keysym names and numbers, and nothing more
(`src/foreign/xkb.lisp`). River owns the keyboard's layout and state.

## Keymaps

A **keymap** is an immutable value: designators and their targets in
insertion order, and five options that apply when it serves as a mode.

| Option | Default | Meaning |
|---|---|---|
| `exit` | `:one-shot` | The exit rule (§ Modes) |
| `held` | 0 | The modifier bits whose release ends a `:release` mode |
| `cancel-p` | true | Cancel keys are added |
| `eats-p` | true | Unbound keys are eaten |
| `through-p` | false | Keys the mode does not bind are looked up in the root keymap (IMP-044) |

A target is a non-nil symbol, a function or a **call**: a list of a command's
name and its arguments, such as `(switch-context 1)`. A symbol whose value is a
keymap is a **keymap target**, and pressing its key enters that keymap. Any other
target is a command. A call passes its arguments as written, not evaluated; a
symbol or a function is called with none. A symbol is resolved at each press, so
redefining a command needs no rebinding (DEC-004).

A keymap is named by a special variable. `update-keymap` is the one function
that changes such a variable after it is defined. `bind`, `bind-keys`, `unbind` and
`defkeymap` all go through it. It runs on the WM thread while orrery runs,
and directly otherwise. Because a keymap is a value, its readers need no
lock. Three rules hold for every writer (DEC-006, DEC-013; REQ-063):

- Keys and options are parsed first, in the caller's thread. An invalid one
  leaves an existing keymap unchanged. A new `defkeymap` that fails leaves
  its variable holding an empty keymap.
- A list of keys, or the rows of one form, lands in one update.
- A symbol or a call that names nothing yet warns, and is bound all the same.
  A config may bind a command that it defines later. So does one whose number
  of arguments the command does not accept. Argument types are not checked, nor
  is a binding checked again when its command is redefined.

`defkeymap` sets a keymap to exactly the bindings it lists. It takes a target
literally, unless it is a form headed by a macro or a special operator, such as
`(lambda () ...)`, which it evaluates. Evaluating it
again drops any key bound since. Its `:documentation` becomes the variable's, which
the `keymap` event publishes as `doc`; without it the variable keeps what it has.

`bind-keys` takes the same rows and adds them to a keymap that exists, whose
other bindings and options stay (IMP-197). Evaluating it again drops nothing: a
row taken out of the form stays bound until `unbind`.

**Headings.** A bind may have a **heading**, a string its key is listed under. It
sits beside the target and takes no part in lookup. In `defkeymap` and `bind-keys` a bare string
between bindings heads those after it; `bind` takes `:heading`. Rebinding a key
keeps its heading unless another is given. `keymap-rows` groups the binds by
heading and target for the `keymap` query (SPEC-001 § Control interface).

`update-keymap` also lists the variable it sets in `*keymap-names*`, which is how
the query finds a keymap by name.

## Bindings

River reports only the keys, buttons and scrolling that orrery has bound. Each
seat holds a table from **trigger**, what river binds for a designator, to river
binding object. A key or a button is its own trigger. A wheel's is a
`scroll-axis`, since river binds both directions of an axis at once. `reconcile-bindings`
runs in every ordinary manage sequence and brings that table to the keys of
the seat's **active keymap** (REQ-064):

- at root, `*root-keymap*`;
- in a mode, the mode's keymap with its cancel keys, then, when it falls through,
  the root keymap's bindings for every other key;
- once the seat is removed, an empty keymap.

`binding-operations` is the pure decision: destroy what is no longer bound,
then create what is missing. A mode change, a `bind` and a seat's removal
therefore all take the same path. Keys and buttons share the table. Only
creating and destroying an object depends on the trigger's type
(DEC-114).

**A press.** The handler finds the seat and designator of the pressed
object, reads the target from the seat's active keymap, and posts the work
to the mailbox. `run-target` then does this:

1. It does nothing if the seat has been removed.
2. It leaves a one-shot mode, so the command may enter another mode.
3. It enters a keymap target, or calls a command with `*seat*` bound to the
   seat and `*press*` to the designator.

An `error` from the target becomes a warning that names the key and the
target. It does not reach the mailbox. Orrery ignores a binding's release,
and it does not repeat keys (DEC-010).

**A scroll.** River sends the distance scrolled along an axis, and leaves the
policy to orrery. `scroll-by` is the pure decision. It adds distance up to a step:
a notch of a mouse wheel, or `*scroll-threshold*` of a touchpad's distance.
Turning back, or lifting the fingers, starts the distance again. A step is then a
press of the wheel scrolled, and scrolling is dropped for `*scroll-cooldown*`
milliseconds. A direction with no target runs nothing, and the window under the
pointer does not see it either.

Wheels need `river_axis_bindings_v1`, which only the pinned fork of river offers
(RFC-005). Where river does not advertise it, wheel designators stay in the
keymap and no object is made for them.

`current-seat` answers `*seat*` during a press. Outside one, as for a
command from the control socket, it answers the **primary seat**: the first
seat river has not removed. It signals an error when called off the WM
thread outside a press.

**The bindings-seat.** Each live seat also has one
`river_xkb_bindings_seat_v1` object, which `reconcile-xkb-seats` creates and
keeps in step. It does two jobs:

- **Eating.** While a mode eats unbound keys, river is asked in every
  sequence to eat the next key, since river disarms after each one. When the
  mode no longer eats, one cancel is sent (DEC-056). A removed seat gets
  none, because the eat request goes with river's seat.
- **Watching modifiers.** River reports a modifier's release only while
  orrery watches it. The watch mask holds the modifiers of the current
  on-release mode, and of every on-release keymap one press away. A command
  that enters such a keymap declares it with the `entered-keymap` trait
  (DEC-061). The watch then starts before the mode does, so a fast tap is
  seen. `seat-known` records which bits river has reported on. An unknown
  modifier counts as neither up nor down (DEC-055).

The slots for both are written before their requests, so a failed watch or
cancel is not repeated. The request to eat is sent every sequence in any
case.

## Modes

A seat is at root or in one **mode**. The mode is the keymap symbol in the
seat's `keymap` slot. There is no stack: entering a mode leaves the one
that was up (DEC-053). Keys are looked up in the mode's keymap alone,
unless it falls through (`through-p`). Then a key that neither the mode nor its
cancel keys bind has its root binding, read at each lookup, so a rebind at root
reaches the mode. A root key that enters a keymap replaces the mode, as any
does. Selection-mode, resize-mode and shape-mode fall through. `project-mode`,
on `Super+a`, is one-shot and does not: a key acts on the current context's
project and returns the seat to root (DEC-471).

The exit rule says what ends a mode (DEC-054):

| Exit rule | A command runs | An unbound key is eaten | A held modifier is released |
|---|---|---|---|
| `:one-shot` | leaves first | leaves | stays |
| `:sticky` | stays | stays | stays |
| `(:release NAME...)` | stays | stays | leaves and commits |

`*cancel-keys*` (Escape, Ctrl+g and space by default) are bound to `leave-keymap`
in every mode that does not opt out. A mode's own binding for the same key
wins. An on-release mode's held modifiers are added to its cancel keys,
because river matches modifiers exactly.

A mode may serve a **gesture**, kept in the seat's `gesture` slot: a pending
window switch, a pending reach step, or `:selecting` while a run of siblings is
selected. `seat-pending` answers the pending switch or step; `seat-switch`
answers only a switch (DEC-385). Three
functions end things, and they differ:

- `leave-mode` is the way out of every mode. It returns the seat to root and
  clears the gesture. With `commit`, it commits the pending switch or step
  first (`commit-pending`; § The window switcher, § Reach). Only a modifier release commits.
- `end-gesture` is for a user action that replaces the gesture, such as a
  click. It leaves the mode only when the mode serves a gesture, without
  committing. A mode with no gesture stays up (DEC-132 and its note).
- `discard-pending` leaves the mode, without committing, only when it serves a
  pending switch or step. Selection-mode stays up. The focus commands call it
  before they read the focused window, so they measure from the committed focus
  and not from the preview (DEC-463).

`enter-mode` signals an error, and changes nothing, when its argument names
no keymap, and does nothing for a removed seat. When the new mode exits on a modifier known to be up already, it
leaves at once and commits. That is how a quick `Super+Tab` switches windows.

**Stopping.** River's eat request outlives orrery's objects, so a stop must
cancel it. The first stop sequence returns every seat to root and cancels
eating. The next one sends `stop` (DEC-062; SPEC-001 § Startup and shutdown). A failure
in the first is a warning and does not hold up the stop.

## The seat and its focus

The seat struct holds everything orrery knows about one river seat: its
proxies, bindings, mode, gesture, modifier state, pointer position, drag,
focus history, selection, the focus river was last sent, and who river has
given its keyboard. Only the WM thread changes it. River's handlers post their
changes to the mailbox, with two exceptions that write at once: `removed`
marks the seat removed, and the three layer-focus events write the slots named
in § Which window has the keyboard. `focus_none` also forgets `sent-focus`
(§ Asking for focus and sending it).

When river removes a seat, `mark-seat-removed` clears its keymap, gesture
and drag. The next sequence destroys its bindings, then its per-seat
objects, then its proxy, and drops the record (DEC-007).

### The focus history

Each seat has one focus history, most recent first. Its entries are
**occurrences**: pairs of a cell and a window (DEC-095). The same window in
two cells has two entries. Every narrower history is a filter over this one
list. The operations in `src/model/focus-history.lisp` are pure and compare
occurrences with `equal` (DEC-106).

| Reader | Answers |
|---|---|
| `seat-stored-history` | The stored list. Used for identity checks and for saving (SPEC-004). |
| `seat-history` | The stored list with a pending gesture's candidate raised (`pending-candidate`) |
| `seat-focus-history` | The windows of one cell from that list, less those the cell does not own. With none, those of its embeds (SPEC-003 § Embeds) |
| `seat-focus` | The first of `seat-focus-history` |

`seat-stored-cell` answers the cell the seat last took the focus in. It
ignores a pending gesture's preview, which `active-cell` follows unless the
candidate is minimised where it is shown (SPEC-003). The restart
state saves from it whether the keyboard is in the pad (SPEC-004).

Readers see the preview, and writers change the stored list. SPEC-003
§ Focus across tiers states the ownership filter, the active cell and
`keyboard-focus`. Those readers are in `src/wm/seat.lisp`, but their rules
are SPEC-003's.

The writers are few:

- `(setf seat-focus)` raises an occurrence and records its cell as the active one.
  For the primary seat it also makes that cell's monitor the focused one
  (`use-monitor`; SPEC-003 § Monitors). A switch of context does that too, without
  a focus.
- `remember-window` adds an occurrence at the back and leaves the focus
  alone. `remember-fallbacks` uses it in every manage sequence, before
  `arrange`: a live seat with no keyboard focus remembers the window that the
  presented cell of its own output shows (DEC-472; SPEC-003 § Focus across tiers).
- `forget-occurrences` drops occurrences from every seat, and from pending
  switches. A pending step needs no drop: it derives its candidate on every
  read (§ Reach). The seat then falls back to what it remembers next.
- `commit-pending` commits a switch or a step: it restores the candidate's
  subject when it is minimised, then stores the history with the candidate
  raised. `replace-stored-history` installs a
  restored history.
- `(setf seat-stored-cell)` moves the keyboard to a cell and leaves the
  history as it is. A restore uses it (DEC-296), and so does the focusing of an
  empty output. Settling the displays uses it without writing the order of use.

The seat's selection is an opaque slot here. A selection applies only while
its window, its tree and the stored history are the same objects it was made
with, so any write that replaces the history voids it. Its rules are in
`src/model/selection.lisp` (SPEC-002).

### Asking for focus and sending it

`take-focus` focuses a window because the user asked: it finds the cell that
shows the window, raises it there, and forgets what river was last sent.
`user-focus` ends the gesture first. `click-focus` is `user-focus` for a
click on a window, a press that starts a drag, or a press on a bar: a title, a
folded strip or a tab. A window that no shown cell holds, and one suppressed where it is shown, change
nothing: `take-focus` and `user-focus` refuse it, and the focus history
filters drop it (REV-043, SL-036; SPEC-003 owns the rest).
Presses on bars are read for the primary seat only.

`send-focus` runs after every other focus write in a manage sequence. For
each seat, it compares `keyboard-focus` with `sent-focus` (REQ-066):

| `sent-focus` | Means | `send-focus` sends |
|---|---|---|
| a window, or NIL | what river was last asked for | `focus_window` or `clear_focus`, when the focus differs |
| `:forgotten` | send again (`forget-sent-focus`) | `focus_window` for a window. For none, `clear_focus` only when a window has the keyboard or river holds a request for one |
| `:restored` | a new process: river's state is unknown | always, even for none (SPEC-004) |

A forgotten focus with nothing to clear becomes NIL and nothing is sent. A
`clear_focus` there would take the keyboard from a launcher that has it (DEC-478).
Two cases follow from the comparison:

- A passive change, such as the fallback after a close, sends a request only
  if the focus is now another window or none.
- A layer surface, such as a launcher, can hold the keyboard while orrery's
  focus stays the same, and orrery does not take it back. It sends its focus
  again when the user asks for a window, or when river reports that no layer
  surface has the keyboard.

`send-focus` writes `sent-focus` after the request, so a failed send is
tried again. `focus_window` can safely be sent twice.

### Which window has the keyboard

`keyboard-focus` is what orrery wants. The event stream's `focus` reports what
river did with it (DEC-300, DEC-305), from three more slots. `send-focus` reads two
of them, `keyboard-window` and `requested-focus`, for one question: whether a
forgotten focus leaves anything to clear (DEC-478). `layer-focus` decides nothing
about what it sends.

| Slot | Holds | Written by |
|---|---|---|
| `layer-focus` | what river last said of its layer surfaces: `:exclusive`, `:non-exclusive` or NIL | river's `focus_exclusive`, `focus_non_exclusive` and `focus_none`, and nothing else |
| `requested-focus` | the focus sent and not yet settled: a window, NIL for `clear_focus`, or `:none` | `send-focus`, after the request; `settle-keyboards` |
| `keyboard-window` | the window river last gave the keyboard, or NIL | `settle-keyboards`; the first two layer events, which set NIL |

`settle-keyboards` runs at the end of every manage sequence, however it ends
(SPEC-001 § Manage sequence). Its rule, `keyboard-window-after`, is pure and
does what river's `manageFinish` does (`Seat.zig`). The first that holds:

1. The session is locked: nothing changes, and the request is held.
2. An exclusive surface has the keyboard: no window; the request is dropped.
3. There is a request: what it named.
4. A non-exclusive surface has the keyboard: no window.
5. Otherwise nothing changes.

The rule copies a river function, and no test fails if river changes it.

## The window switcher

`switch-window` starts a **pending switch**: a snapshot of candidate
occurrences and a position in it (DEC-058). The candidates are
`switch-occurrences`: the windows the seat remembers, each in the cell that
shows it (`showing-cell`), minimised or not, with the present focus first
(DEC-264, DEC-358). A remembered window that
no cell holds any more also stays, until its occurrence is dropped. Choosing
one changes nothing. The position starts at 1,
the previous window. With fewer than two candidates, nothing happens. The
command then enters `*switcher-keymap*`, which exits on the release of
Super.

- **Preview.** The candidate's window is resolved to the cell that shows it
  at every read, and raised over the live stored history. Focus, the layout
  and the focus ring all follow it, and nothing is written. The candidates are on
  all outputs; a preview on another does not make that one the focused output
  until the commit. A minimised
  candidate is shown restored: the plan is evaluated from a forest with its
  marks cleared (`unsuppressing`, DEC-357). Minimising the candidate
  mid-switch keeps it a candidate (DEC-363). The snapshot
  fixes only the order of candidates.
- **Step.** `switch-next` moves to an older window and `switch-previous` to
  a newer one, wrapping. A step passes over a window that has closed or that no
  shown cell holds, for one circuit at most; with no other candidate it stays where
  it is. The snapshot keeps those windows, so a layer shown again mid-switch is
  offered again (DEC-479).
- **Commit.** Releasing Super restores the candidate when it is minimised,
  with the containers above it, then stores the history with the candidate
  raised and makes the cell that shows it the seat's active cell. The focus is then
  sent even if unchanged.
- **Discard.** Every other way out of the mode drops the switch without
  storing it (REQ-067). A click or a context switch that ends the mode then
  writes its own focus.
- **A window that goes.** An occurrence dropped from the history leaves the
  snapshot too, unless a shown cell still shows its window. The position
  follows the candidate. When none is left, the switch ends and the mode
  stays up until Super is released.

SPEC-003 § Focus across tiers states when showing or hiding a tier, or a pad
operation, discards a switch.

## Reach

`reach-<side>` (Super+Alt+arrow by default) moves the focus in a direction,
as `focus-<side>` does, but can also land on an inactive tab or a minimised
bar (DEC-359, DEC-362). SPEC-002 § Plan queries states the pool and the step.
The first key starts a **pending step** and enters `*reach-keymap*`, which
exits on the release of Super or Alt; further keys step on from the
candidate.

- **The step.** A `pending-step` holds only its subject, a window or a
  container by id, and the cell it was taken in (DEC-364). The subject's
  window is derived on every read (`subject-window`: a container's most
  recent open window it owns), so a container stop whose current window
  closes or is minimised moves to its next open window. A window stop that
  is minimised stays the candidate (DEC-363).
- **Resolution.** A subject resolves only while its cell is shown and owns
  its window (`step-resolution`). A step that does not resolve is
  **unresolved**: it stays in the slot, previews nothing and commits
  nothing, and resolves again if its window becomes owned and shown again.
  A reach key then steps from the focused window.
- **Preview.** As the switcher's: the candidate is raised in `seat-history`,
  a minimised subject is shown restored, nothing is written. Each step
  measures on the cell's plan evaluated without the preview (`fresh-plan`
  with PREVIEW nil, DEC-366).
- **Commit.** Release restores the subject when it is minimised, a container
  with the marks inside it kept, then raises and focuses its window
  (`commit-pending`, REQ-067).
- **Discard.** Escape, a click, a context switch or a display change ends
  the step uncommitted. A step that resolves is captured by the departure
  rules as a switch is (SPEC-003); an unresolved one is not.

## Pointer drags

A **drag** is one pointer operation on one window. The seat's `drag` slot
holds a `drag` value, `:ending`, or `nil`. The value keeps the state at the
grab: the kind, cell, window, start point, plan and edges. A step replaces
the value.

| Request | On a tile | On a float |
|---|---|---|
| `:move` | `:move`: place the window where it is dropped | `:move`: move the whole float's box |
| `:resize` | `:resize`: move container edges | `:grow`: move inner edges, or the sides of the float's box |

A `:move` carries an **item**: a window, a folded container or a whole float. It is
either *live*, when a whole float follows the pointer, or *placing*, when nothing moves
until the release. Super+MouseRight flips the destination between tiled and floating.
Shift and Alt are read from the seat and never stored. Shift inverts the destination
while it is held, and Alt makes any carry a swap of places, Shift held or not (DEC-371,
DEC-379; IMP-188).

**Proposal and hint.** After `arrange`, `propose-drops` stores in each running `:move`
what a release would do now (`drop-proposal`), and the box the item would land in
(`hint-box`, which evaluates `dropped` on the cell's collections). Chrome draws that box
and hit-tests nothing. No hint means no drop (DEC-372, DEC-381, DEC-387).

**Embeds.** A drag's cell is the one whose plan was grabbed. What the drag changes may
be stored in the home of an embed that the cell shows. A resize has a *grip* for each
cell that stores a container owning one of its edges, so a corner can write two trees.
It lives while each is as the drag last wrote it. A drop has one function,
`drop-edits`, which answers an edit for each cell it changes. The release stores them,
and the hint is drawn from the host as they would leave it. SPEC-003 § Embeds says where
a window ends up. A swap across an embed's edge, and a container dragged out of one,
get no hint.

The grab point picks the edges from a three by three grid over the window: a
corner picks two, a side one, and the centre the nearest (DEC-123). On a
tile, an edge that no container can move falls back to the opposite edge,
and is dropped when that one cannot move either. A resize drag resizes a
strip's columns too: the nearest container that owns the edge moves it, a split
inside a column before the strip (DEC-323). So a column's right third changes
that column alone, its left third trades width with the column before it, and
the first column's left edge starts a drag that moves nothing.

**Starting.** `start-drag` needs all of these (REQ-068):

- The running binding is a button (`*press*`), or the press was on a bar,
  which needs no binding. River sends `op_release` only for a button, so a
  key or a control call is refused (DEC-126).
- The session is unlocked, the seat's slot is empty, and no seat has a drag
  running.
- The pointer is over a window, or over a folded container's strip in a float
  (`press-site`). `drag-start-site` looks through the tiers
  from the top down. It reads their frame plans, so a press during a slide hits
  the tile drawn under the pointer, and it passes over a closed window to the
  open one beneath (DEC-332). It finds nothing when the output under the pointer
  is not as the last render drew it, when a plan it looks through is stale, when a
  cell that output shows has a fullscreen window, or when an open window zooms the
  cell it hits. A drag acts
  only on what the user can see (DEC-128, DEC-133).
- A tile's strip is at rest. A press on a tile of a sliding strip focuses the
  tile and starts no drag. A float's drag starts and runs while the strip beneath
  it slides (DEC-339).

On a strip in a float the drag acts on the float, never on the tile beneath. A swap
press takes hold of the whole float. A resize moves the sides of the float's own box,
picked over its outline, and does nothing when the float is minimised (DEC-470).

A press that finds a window focuses it as a click does, even when there is
nothing to drag. The drag then takes a fresh plan, since that focus may have
changed the old one, and `op_start_pointer` is sent.

A scroll that a tile drag causes, by its press, a step or its release, is drawn at
once and does not slide (DEC-339).

A press on any title, tab or folded strip starts a hold through `grab-bar`, when the
seat's chrome pointer recorded a left press on that surface (DEC-376). A touch, a
tablet or another button clicks, as does a press that meets any other unmet condition.
A press whose own focus makes the cell show a zoom starts nothing (QUE-009). A press
released without motion leaves the float's stored box as it was.

**Stepping.** River's `op_delta` gives the total motion since the grab. Each
step starts from the tree or box at the grab and applies that total, so
rounding does not build up. A resize writes the tree, a move or a grow
writes the float's box (DEC-120). A placing carry writes nothing but the start box of
a whole float: `write-carried-boxes` writes a carried float's box before `arrange`. A
move or a grow reads the area and style as they are now.

**Liveness.** A drag may act only while its premise holds. Every kind needs
its cell shown, that cell to own the window (SPEC-003 § Ownership), the window
open and the session unlocked. So hiding the window's tier ends its drag, and
so does showing a higher tier that holds the window (DEC-321). Beyond that:

- A move needs its item still in the kind of place the grab found, in a drawn
  tier; below the threshold, also in the same shade. Edits by others do not end
  it (DEC-375).
- A grow needs its window to be still a float of the cell, and the float's tree
  as the drag last wrote it when it moves inner edges.
- A resize needs the tree the drag last wrote, and the floats,
  area and style its plan was made with. It also needs the focus history to
  name that tree's tiles in the same order. Floats in the history do not
  count, so hiding the floats leaves a tile's drag running. It ignores the
  camera: widening a strip's column can scroll it, and each step is computed
  from the grab's plan.

**Ending.** `op_release` ends a drag. A placing carry first applies its stored
proposal, if the output is as last drawn, the pointer is still on the drag's
output (a drop onto another is refused, IMP-276), the cell's plan is current, the
carry is
still live and no window the proposal depends on has closed. Motion, or a change of Shift or Alt, in
the release's own sequence does not change the drop. A live float takes the final motion
(DEC-387). `settle-drags` runs right after `arrange` and ends any drag whose premise
broke in that sequence. It also ends a resize while a fullscreen or maximised float is
drawn over the tiles, where no drag could start (QUE-009); a placing carry runs on there
with no proposal (DEC-389).
Either way, `op_end` is sent and the slot is `:ending` until the next
sequence begins, so a new drag cannot replace an `op_end` that river has
yet to apply. A removed seat's drag is dropped with no `op_end`, as there
is no seat left to send it on.

The cursor does not change during a drag. `*cursor-theme*` sets the theme
for every seat, and is sent once per value.

### Presses on bars (REV-043, SL-036)

A press on a bar is a click, a double-click or the start of a drag
(DEC-333, DEC-344). A single click never waits to see whether a second follows.

**Which presses count.** Chrome answers the press region that a press landed in
(SPEC-010 § Press regions). It describes the frame on screen, which the state may have
left behind, so `press-chrome` checks it first. The press does nothing unless:

- it is the primary seat's, and its surface is still live;
- the region's cell is shown and still draws the region's window;
- the window is still the region's subject or inside it, the subject is still in the
  cell, and no container around the subject is minimised.

A press that counts first focuses the output of the bar's cell, when that is not
the focused one.

| On | Click | Double-click | Drag |
|---|---|---|---|
| an open float's title | focuses | minimises | moves it |
| a shaded (minimised) float's bar | restores and focuses | ends restored and focused | moves it, still shaded; the focus stays |
| a tile's own title | focuses | minimises | places it |
| a minimised tile's or window's bar or tab | restores and focuses it | the same; the second press is ignored | places it |
| a minimised container's bar or tab | restores it, and focuses its most recent open window if it has one | the same; the second press is ignored | places the container; moves it, when it is a whole float |
| any other tab, or an open container's bar | focuses; nothing when no window is open | no meaning | places it |

**Recognition is pure** (`src/model/gesture.lisp`). A `press` value holds the
subject, the cell, the time, `shaded-p` and `title-p`. The time is an argument,
and no function there reads a clock. A press is the second of a double-click
when both presses are on the title of the same open subject in the same cell,
within `*double-click-interval*` milliseconds (300 by default; a user variable,
read in `src/wm/seat.lisp`), with no drag between. It minimises, and a third
press starts again. After a click restores, presses on any bar are ignored for
one interval, counted from the event that restored, because the bar has moved
from under the pointer (DEC-344).

**When it acts.** A bar acts on the release, since the press may start a drag:
`press-bar-region` focuses an open item and takes hold of it with `grab-bar`; a shaded
one is held without focus.

- No motion is applied until it passes `*drag-threshold*` (8 pixels by default). From
  then the gesture is a drag. A `:move` released below it is a click (`drag-finish`).
  The threshold applies only to drags begun on a bar.
- A lost hold does nothing: the window closed, or was opened or minimised by
  other means, even when its shade changed and changed back, or its float was
  replaced by one of the other shade.
- Where `grab-bar` starts no hold, no release follows, and the bar acts on the
  press.
- A pointer resize begun on a shaded float's bar starts nothing.

The seat holds the last press and the ignore-until time in `seat-clicks`. The
clock is read in `src/river/river.lisp` as the event arrives, not when the
manage sequence acts on it.

## Source boundaries and verification

The decisions are pure functions in `src/model/` (L1): `keys`, `keymap`,
`mode`, `reconcile`, `focus-history`, `switch`, `drag` and `gesture`. They know no seat
and no river object. The appliers are in `src/wm/` (L2): `seat`, `bindings`,
`mode` and `drag`. Only `src/wm/bindings.lisp` creates or destroys river
binding objects. Only `src/wm/mode.lisp` puts a seat into a mode or takes it
back to root. `src/session/keymaps.lisp` (L4) holds the keymap writers.

This spec cites other files without governing them. `src/river/river.lisp`
(SPEC-001) holds the event handlers. `src/wm/wm.lisp` (SPEC-001) sets the
order of the manage steps. `src/commands/commands.lisp` holds the focus,
mode, switcher and drag commands, and `src/commands/keymaps.lisp` the shipped
keymaps. The shipped bindings are defaults, not part of this contract.

| What to check | Evidence |
|---|---|
| Parsing, printing and errors | `t/keys.lisp` |
| Keymap values, options and targets | `t/keymap.lisp` |
| Exit, watch and eat decisions | `t/mode.lisp`; `t/modes-headless.lisp` against river |
| Binding reconciliation and presses | `t/reconcile.lisp`; `t/bindings.lisp` against river |
| Focus history, focus requests and seat removal | `t/focus-history.lisp`, `t/seat.lisp`, `t/layer-shell.lisp`; `t/pointer-headless.lisp` for clicks against river |
| The switcher | `t/switch.lisp`, `t/seat.lisp` |
| Drags | `t/drag.lisp`, `t/drop.lisp`, `t/drag-session.lisp`; `t/drag-headless.lisp` against river |
| Presses on bars | `t/gesture.lisp` (pure); `t/drag-session.lisp` |

The requirements are pending. No evidence has been checked against their
criteria yet (IMP-034). Tests must supply every shipped default they read
(STD-001).

## Decisions

The decisions this spec draws on. Where a decision and its later note
differ, this spec follows the note and the code.

- Keys and keymaps: DEC-003, DEC-004, DEC-006, DEC-012, DEC-013, DEC-113.
- Bindings: DEC-007, DEC-009, DEC-010, DEC-052, DEC-114.
- Modes: DEC-053 to DEC-057, DEC-061, DEC-062, DEC-463.
- Focus: DEC-008, DEC-095, DEC-104, DEC-106, DEC-115, DEC-129, DEC-132, DEC-472,
  DEC-478.
- The switcher: DEC-058, DEC-155, DEC-264, DEC-479.
- Drags: DEC-120, DEC-122 to DEC-124, DEC-126 to DEC-128, DEC-130, DEC-131,
  DEC-133, DEC-134, DEC-321, DEC-323, DEC-332, DEC-333, DEC-339, DEC-344,
  DEC-371, DEC-372, DEC-374 to DEC-379, DEC-381, DEC-384, DEC-387, DEC-389,
  DEC-390, DEC-470.

Scope decisions by the user, 2026-12-15: SPEC-003 owns the focus rules that
depend on the display. Pointer drags belong here. The selection belongs to
SPEC-002.

## Concerns

- **A mode that cannot be left (RSK-005).** While a mode eats keys, the
  keyboard reaches no window. Cancel keys, the early modifier watch and the
  two-phase stop are the controls. Nothing refuses a sticky
  keymap that eats keys, opts out of cancel keys and binds no exit. With no
  gesture to end, such a mode lasts until a call from the REPL or the control
  socket, a stop, or the seat's removal.
- **An undeclared on-release keymap.** A command that enters one without the
  `entered-keymap` trait gets no early watch. If the modifier is released
  before the watch starts, the mode stays up until it is pressed and
  released again, or cancelled.
- **Bindings under a lock (RSK-007).** The WM records the lock, but only
  drags and the event stream's `focus` read it. Nothing on the press path
  checks it.
- **A grab that outlasts a lock (ISS-012).** A grab that is active at a lock
  keeps the lock screen from the pointer until unlock, because river defers
  `op_end` (DEC-134).
- **The primary seat (IMP-144, IMP-075).** Focus is kept per seat, but plans
  follow the primary seat, and a new window joins its history only. A second
  seat can have its keyboard on a window the layout hides.
- **Several keyboards on one seat.** River's last modifier update is taken
  as the seat's state. Releasing a modifier on one keyboard ends an
  on-release mode that another keyboard still holds.

## Open questions

- **Keys that pass through a mode (IMP-044).** Modes repeat the root keys
  they want to keep.
- **Key repeat (IMP-072).** Opting in would amend DEC-010.
