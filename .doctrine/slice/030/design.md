<!-- doctrine:section sec-01 -->
## What changes, and where the boundary sits

### What the user gets

A **pad** is a named place to put a window out of the way without closing it. A
command sends the focused window to a pad: the window leaves the context it was
focused in. It stays drawn only if the pad is the one shown, or if another
shown context still holds it; otherwise it disappears until the pad is
summoned. Sending never changes which pad is shown. Summoning the pad draws its windows over
whatever context is current, over a dim of everything below. Summoning also
gives the pad's most recent window the keyboard. Summoning a second pad
replaces the first one on screen. The first pad's windows are hidden, not
moved, and come back unchanged when that pad is summoned again. Toggling the
pad that is shown hides it. Toggling an empty pad launches its application, and
the new window opens in the pad.

Each pad is named in the user's config, with the application it launches and
how its window is recognised: a terminal pad, a music-player pad. A pad keeps
its windows across workspace switches and across restarts. Which pad was shown
is forgotten on a restart; SL-032 keeps it.

### What changes in the program

SL-029 made the display a stack of **tiers**. A tier is one cell's tiles or one
cell's floats. Two cells were shown: the current context's (the **presented
cell**) and the pinned context's. This slice adds a third cell at the top of
the stack: the cell of the **shown pad**. Unlike the other two, it can be
absent.

```mermaid
flowchart BT
  subgraph presented["presented cell (current context)"]
    T[tiles] --> F[own floats]
  end
  F --> P["pinned cell: floats"]
  P --> D["pad dim (chrome)"]
  D --> Q["shown pad's cell: floats<br/>only while a pad is shown"]
```

The stack reads bottom to top. The dim is chrome of the pad tier, not a tier
of its own, and it is drawn only while the pad tier draws a window.

The work is in six places:

1. **State.** A pad is an ordinary context of role `:pad` outside the
   sequence, found by its name. The WM gains two fields: the current pad and
   whether it is shown (§ Pads and the shown pad).
2. **Display.** The shown cells become presented, pinned, then the pad when it
   is shown. A hidden pad is left out of the list, so its windows are hidden by
   the existing rule that hides a window no plan places (§ The display).
3. **Focus.** A summon focuses the pad for the seat that asked. Hiding or
   replacing a pad returns any seat it held to the base (§ Focus).
4. **Arrival.** A window launched for a pad is claimed at adoption and goes
   straight into the pad, never touching the current context (§ Spawning into
   a pad).
5. **Dim.** One full-output chrome item under the pad's windows (§ The dim).
6. **Commands and restore.** `send-to-pad`, `show-pad`, `hide-pad` and
   `toggle-show-pad` ship unbound in `src/commands/pads.lisp`; restore keeps every pad
   (§ Commands, § Save and restore).

Nothing in composition, covering or the tier model changes. SL-029 built them
for a list of any length. What changes is the code that assumed the list holds
exactly two cells.

### In scope

- The `:pad` role, the pad lookup by name, and the two WM fields.
- A third shown cell, and the code that assumed two.
- Focus on summon, and the departure rule after every pad operation.
- `toggle-floating` on a pad window tiles it into the current context, as it
  does for a pin (DEC-278).
- A one-shot window claim, the generic mechanism behind a pad's spawn.
- The pad dim and its style key.
- The four pad commands and the pad definition they read, in `src`.
- Keeping pads through a restart.

### Out of scope

- Saving which pad is shown, and focus on restore of a shown pad: SL-032.
- A visibility toggle for each tier, and its query surface: IMP-127.
- Telling a pad's floats from the current context's beyond stacking and the
  dim: QUE-016.
- Zoom above the tiers: IMP-128. Zoom stays as SL-029 left it (DEC-271): a
  maximised window hides the other windows of its own tier only, so a maximised
  pad float hides the pad's other floats and nothing else; a fullscreen window
  covers every tier above it, the pad and its dim included.
- Removing a pad, sweeping a pad, and click-to-dismiss on the dim.
- Window rules that send an application to a pad: IMP-033.
- More than one output: IMP-004.
- A pad holding a group (floating containers, IMP-093), and tiled pads
  (IDE-024).

### What governs this

| authority | how it binds |
|---|---|
| ADR-002 | The pad fields are WM-thread state. The commands run on the WM thread, as every command does. |
| ADR-004 | A pad's tier is derived from its cell's plan, as every tier is. Nothing stores pad geometry. |
| ADR-005 | A pad is a context with one cell. A window in a pad is a float in that cell, not a flag on the window. |
| DEC-252 | A pad is stored outside the sequence. Readers of membership take `all-contexts`. |
| DEC-253 | Focus is per window: a workspace switch keeps focus on a focused pad window. |
| DEC-254 | A shown pad does not hide the current context's own floats. |
| DEC-255 | `move-to-context` stays detach-only, as `send-to-pad` relies on. |
| DEC-257 | An overlay draws floats only. A pad holds no tiles. |
| DEC-258 | Several pads may exist. Which one is shown is display state. |
| DEC-263 | The departure rule, which DEC-284 extends to pad operations. |
| DEC-267, DEC-270 | The topmost tier that holds a window owns it. |
| DEC-094 | A live window that no plan places is hidden. No second hide rule. |
| DEC-289 | The pad commands and `define-pad` are in `src`, unbound. The user's config holds pad definitions and key bindings only. |
| REQ-017 | Its three acceptance criteria verify in this slice. |
| POL-001, POL-002 | Zero warnings. The default-perturbation run is green at the end. |
| STD-001..003 | Tests supply their own pad definitions and spawn functions. Assertions state what is drawn. One pad fixture in `t/fixtures/`. |

The slice's own decisions are DEC-278, DEC-279, DEC-281 to DEC-285 and DEC-287 to DEC-289 (DEC-289
supersedes DEC-286), and
ASM-006 (a pad application sets its app-id before its first commit).

<!-- doctrine:section sec-02 -->
## Pads and the shown pad

### A pad is a named context

A pad is a context of role `:pad`, stored outside the sequence in
`wm-overlays` beside the pinned context (DEC-252, DEC-279). It has one cell,
like every context. That cell's floating list holds the pad's windows. Its name
is its identity: a pad is found by name with the `find-context` that already
resolves names over `all-contexts`. Pads and workspaces share one namespace, so
a name held by a workspace cannot name a pad. `name-context` already refuses
the clash. It gains one refusal: it does not remove a pad's name (NIL), since a
pad without a name is one no command can find.

`context-role` gains its third value. Nothing that reads roles generically
changes: `context-layers` gives `(:floating)` to any role but `:sequence`, so a
pad draws floats only (DEC-257), and `overlay-cell-p` is true of a pad's cell.

```lisp
(defun ensure-pad (name &optional (wm *wm*))
  "The pad of WM named NAME, made if there is none: a context of role :PAD
outside the sequence. Refuse, and return NIL, when NAME is not a non-empty
string or belongs to a context that is not a pad. Both checks come before
ADD-OVERLAY, which writes WM-OVERLAYS at once, so a refusal leaves no unnamed
pad behind.")
```

A pad is never removed in this slice. Tidying reads the sequence only
(`tidy-contexts` over `context-sequence`), so an empty pad stays. A pad's
definition, meaning the application it launches, how that application's window
is recognised, and where it floats, is the user's config, through `define-pad`
(§ Commands). The pad primitives know a pad only by its name.

### The shown pad

The WM gains two fields beside `wm-overlays`. Only `context.lisp` and restore
write them, as for `wm-overlays`.

| field | value | meaning |
|---|---|---|
| `wm-current-pad` | a `:pad` member of `wm-overlays`, or `nil` | the pad in the display's one pad position |
| `wm-pad-shown-p` | boolean; true only with a current pad | whether that pad is drawn |

The fields are on the WM, not the seat. With one output there is one display,
so per-WM, per-seat and per-output name the same thing. IMP-004 decides where
they move when there is a second output. There is no generic per-tier flag
structure; IMP-127 adds one for every tier. Prose calls this state "the shown
pad". Code avoids the word "slot", which already means a struct slot in the
display code.

A pad is **shown** when it is in the display stack: when it is the current pad
and `wm-pad-shown-p` is true. That holds for an empty pad, and for a pad a
fullscreen window below covers. "Shown" is a fact about the stack, not about
what reaches the screen.

Hiding keeps the current pad, so the next show needs no name. Sending a window
to a pad changes neither field (DEC-282). It does change what is drawn: it
moves the focused occurrence out of its source cell (`move-to-context`), so the
window disappears unless the destination is the shown pad or another shown cell
still holds it.

```mermaid
stateDiagram-v2
  [*] --> None
  None --> Shown_A: summon A
  Shown_A --> Hidden_A: hide
  Hidden_A --> Shown_A: show, or summon A
  Shown_A --> Shown_B: summon B
  Hidden_A --> Shown_B: summon B
  Shown_A --> Shown_A: summon A (focus again)
  None: no current pad
  Shown_A: A current, shown
  Hidden_A: A current, hidden
  Shown_B: B current, shown
```

Restore enters at `None` (DEC-285). Sending to any pad, shown or not, is a
self-loop on every state.

### The primitives

`src` exports one lookup (`ensure-pad`), two setters and a query (DEC-282,
DEC-289). Each runs on the WM thread. Each setter ends with the pad departures
of § Focus. No list of pad contexts is exported; nothing needs one yet.

```lisp
(defun summon-pad (pad seat &optional (wm *wm*))
  "Make PAD WM's current pad and show it, then focus it for SEAT (design
§ Focus). Summoning the pad already shown focuses it again. Returns PAD.")

(defun pad-shown-p (&optional (wm *wm*))
  "True when WM's current pad is in the display stack, empty or covered.")

(defun (setf pad-shown-p) (shown-p &optional (wm *wm*))
  "Show WM's current pad when SHOWN-P is true, without a focus request, or hide
it, keeping it current. Showing with no current pad is refused.")

(defun shown-pad (&optional (wm *wm*))
  "WM's current pad when it is shown (PAD-SHOWN-P), else NIL: the query a
toggle reads.")
```

These names do not collide with the pad commands (`show-pad`, `hide-pad`,
`toggle-show-pad`). The commands are `defcommand`s in `orrery.commands`, whose
exports the `orrery` facade re-exports beside the primitives, so a primitive of
the same name would clash with them.

A toggle is composed from the query and the setters: hide when the named pad is
`shown-pad`, else summon it (§ Commands). A toggling primitive would make the
config read state before it could set any (DEC-243).

<!-- doctrine:section sec-03 -->
## The display

### One function states the stack

Today `shown-cells` lists two cells: the presented cell, then the pinned
context's cell. `owned-windows` repeats that order in its fallback for a cell
that is not shown: `(cons cell (rest shown))`. The order is in two places, and
the second one is wrong once there is a third cell.

One function now builds the stack, and both readers call it (DEC-281):

```lisp
(defun display-cells (wm &key (presented (presented-cell wm))
                              (pad (and (wm-pad-shown-p wm) (wm-current-pad wm))))
  "The cells WM's display stacks, bottom to top: PRESENTED, the pinned
context's cell, then PAD's cell when PAD is given."
  (append (list presented (context-cell (pinned-context wm)))
          (and pad (list (context-cell pad)))))

(defun shown-cells (&optional (wm *wm*))
  "The cells on display, bottom to top: DISPLAY-CELLS of WM as it stands."
  (display-cells wm))
```

`owned-windows` asks the same function where a cell that is not shown would
sit:

| the cell | reckoned as | so |
|---|---|---|
| shown | `shown-cells` | unchanged |
| a pad's cell, not shown | `(display-cells wm :pad pad)` | it takes the pad position, in place of any shown pad |
| a sequence cell, not shown | `(display-cells wm :presented cell)` | it takes the presented position and keeps the shown pad above it |

The pinned cell is always shown, so it never takes the fallback.

With the pad third, the tier order is `tiles < own floats < pinned < pad`,
and that order comes from the list alone. `showing-cell` scans the list top
down, so a pad window is found first with no change. `compose-display`,
`covering-windows`, `owned-tiers` and `drawn-tiers` already take a list of any
length.

### A hidden pad is not in the list

When `wm-pad-shown-p` is false, `display-cells` leaves the pad out. Its windows
then have no plan entry in the composed display, and the existing rule hides
them: `plans-render-operations` sends `:hide` for every live window no plan
places (DEC-094). There is no second hide rule and no visibility flag on a tier
or a placement.

Because the hidden pad is not in the list, it covers nothing. A window held by
both a hidden pad and the pinned cell, or the current context, is drawn by the
lower tier, as if the pad did not exist. That is RFC-003 §2.4's rule: the
composed plan reads only the visible tiers.

### What omission costs: a stale plan, read once

`arrange` replans each shown cell on every pass, so a hidden pad's stored plan
is not refreshed. Nothing reads it while the pad is hidden. The pass that shows
the pad replans it before render reads it.

A summon and the next `arrange` can be separated by other work in the same
drain. A reader that acts in that gap reads a stale plan. The one such reader
is `drag-finish`: a river `op_release` in the same drain as a summon would read
the pad tier's old hit rectangles through `tiers-above`. It gets the check that
`drag-start-site` already makes: drop only when the cell stack is the one the
last render drew (`wm-rendered-cells` equal to `shown-cells`). Otherwise the
drop is abandoned and the drag ends. The check catches a stack that changed
since the render, which is what a summon or a hide does. It says nothing about
whether each rectangle is fresh. That stays with the checks `drag-finish`
already makes on the drag's own cell (`drag-live-in-p`, `same-tiles-p` against
`fresh-plan`).

One gap is accepted (user, 2026-12-14). A move between overlays changes what
covers the base without changing the cell stack. Say a pad is shown, seat 2
sends a pinned float from the pin to the pad, and seat 1 releases a swap drag
in the same drain. The pad's plan has no placement for the float until the
next `arrange`, so the drop can swap a tile the last frame showed covered. It
needs two seats and one drain, and the result is a tile swap the user can
undo.

### A window in two shown tiers

When a window is in a shown pad and in a lower shown tier, `compose-display`
removes the lower entry (`plan-without`). The window is drawn once, in the
topmost tier that holds it (DEC-267). The lower cell's own plan keeps its
entry, so REQ-038's one entry per occurrence still holds for the cell plan.
That is the reading the user agreed on 2026-12-14 (run node inq-4). There is
no code change. At reconcile, the scope's objective 3 and RFC-003 §6 are
reworded from "the lower entry hidden rather than dropped" to "drawn once, in
the topmost tier that holds it; its cell plan keeps it".

### Readers that assumed two cells

Every reader of the tier stack was checked for the assumption (run node inq-8).
These change:

| site | assumption | change |
|---|---|---|
| `shown-cells` (`src/wm/context.lisp`) | exactly presented then pinned | `display-cells`, above |
| `owned-windows` | a cell not shown sits below the pin | `display-cells` with a key, above |
| `drag-finish` (`src/wm/drag.lisp`) | the plans it reads are fresh | the rendered-cells check |
| docstrings of `wm-overlays`, `switch-occurrences`, `keyboard-focus` | "the pinned cell" as the only overlay | name the pad |
| `t/tiers.lisp` | `shown-cells` has exactly two cells | state the stack with and without a shown pad |

These are generic already and do not change: `overlay-cell-p`,
`enter-context`'s skip of an overlay cell, `keyboard-focus`'s fallback,
`showing-cell`, and the membership tests over `shown-cells` in `arrange`,
`render` and the drags. The chrome is already per tier (DEC-260), so a pad's
focus ring and strips need nothing new. The focus helpers in
`src/commands/commands.lisp` are § Focus's.

<!-- doctrine:section sec-04 -->
## Focus

Focus is per seat and per window (DEC-253, DEC-263). This section has four
parts: what a summon focuses, what every pad operation does to the other
seats, why a workspace switch needs nothing new, and the command helpers that
said "pin" where they mean "overlay".

### What a summon focuses

`summon-pad` writes the shown-pad fields (§ Pads and the shown pad), runs the
departure rules below, then makes one focus request, for the seat that asked
and no other (DEC-283). Last, it records the seat and where its keyboard now is
in `wm-pad-summoner` (§ Spawning into a pad). The focus request is:

1. The window that seat focused most recently among the pad's live floats, read
   from its **stored** history (`seat-stored-history`). The pending-switch view
   (`seat-history`) would offer a window the seat is only previewing.
2. Else the pad's **front float**: the one that will stack highest. That is the
   last float in `show-floating`'s order, the primary seat's history over the
   floating list, computed from the cell's floating list. The pad's stored plan
   is stale until the next `arrange` (§ The display), so it is not read.
3. Else nothing: an empty pad makes no request.

The request goes through `user-focus`, which ends the seat's gesture, as a
click does. `user-focus` finds the cell through `showing-cell`, which reads
membership, not plans, so it finds the pad as soon as the fields are written.
Summoning the pad already shown requests focus again, which also takes the
keyboard back from a layer surface.

`show-floating`'s ordering becomes one function that both callers use, so
"front" cannot drift from what is drawn on top:

```lisp
(defun floating-order (floating positions)
  "FLOATING, ((child . box) ...), bottom to top: by focus recency in POSITIONS
\(HISTORY-POSITIONS), least recent first; never-focused entries first in stored
order; the sort stable. A new list.")
```

`show-floating` calls it with its plan's history. The summon calls it with the
primary seat's history, which is what the plan's history is built from.

### Every pad operation is a departure

DEC-263's departure rule says a seat whose focus leaves what is drawn falls back
within the base. It listed closes, moves, pins and unpins. DEC-284 adds every
pad operation: summon, hide, replace (a summon while another pad is shown),
send, and a claimed arrival (§ Spawning into a pad). Detaching a window from a
pad (`detach-window`) is not a pad operation: it runs no departures, and a
preview of the window resolves as for any removal (user ruling, 2026-12-15;
RV-164 F-5).

Without the rule, two things go wrong. Once a hidden pad leaves the shown
cells, `active-cell` already falls back to the presented cell. But the stored
pointer, `seat-%active-cell`, still names the pad, so showing the pad again
would silently pull every such seat's keyboard back. And a seat with a pending
switch keeps a candidate that resolves through `showing-cell`, so a preview of
a shared window can jump from one tier to another.

One function runs both rules for every live seat, after the operation's write
and before the summon's focus request:

```lisp
(defmacro with-pad-departures ((wm) &body body)
  "Run BODY, a pad operation that writes WM's display, then settle every live
seat against the stack BODY left (DEC-284). Each seat's pending candidate, its
window and the cell that window resolves to, is captured before BODY and
compared after it.")
```

**Pointer rule.** Clear a seat's stored pointer, `seat-%active-cell`, when
either holds:

- the cell it names is no longer in the shown cells;
- it names an overlay cell that owns no live window in the seat's stored
  history (`owned-windows`).

A cleared pointer is how `forget-occurrences` already sends a seat's keyboard
back to the base: `active-cell` reads nil as the presented cell, whichever cell
is presented later. Both clear it through one helper.

The test reads membership, not plans. A stale plan before `arrange` does not
trigger it, and neither does a fullscreen window drawn over an overlay. The
history itself is kept, so a later explicit summon can still use it.

**Preview rule.** Discard a pending switch, ending the gesture without
committing it, when after the operation any of these holds:

- the switch is gone, or its candidate is a different window from the one
  captured;
- the captured window resolves to a different cell;
- no cell resolves it.

A preview whose window survives where it was is kept. The macro captures the
candidate's window and its resolved cell before BODY runs. Both are needed.
After BODY, `active-cell` already reads the new stack, so the old cell is lost.
And BODY can change the candidate itself: a move detaches the window through
`forget-occurrences`, whose `switch-drop` moves the switch on to the next
window in the snapshot, which may sit in the same cell. That is right for a
close, but under a pad operation the previewed window has left the display, so
the switch is discarded, not moved on.

```mermaid
sequenceDiagram
  participant C as command
  participant W as with-pad-departures
  participant S as each live seat
  C->>W: summon-pad B (seat 1)
  W->>S: capture each candidate's window and cell
  W->>W: write current pad = B, shown = true
  W->>S: pointer rule, preview rule
  C->>S: user-focus seat 1 on B's target window
```

The cases the rules must get right, each a test:

| case | outcome |
|---|---|
| hide while a pad window has a seat's focus | that seat's keyboard returns to the base; showing again does not take it back |
| replace A by an empty B while A has focus | the seat falls back to the base, and B makes no focus request |
| a seat previewing a window of the outgoing pad | its switch is discarded |
| a seat previewing a pin window that the incoming pad now holds | its switch is discarded, because the window's cell changed |
| a seat previewing a base window that another seat sends to a hidden pad, with another base window next in its switch | its switch is discarded, not moved on to the next window |
| a seat whose only pin window the summoned pad takes | its pointer is cleared; hiding the pad does not snap it back to the pin |
| a fullscreen window drawn over an overlay that holds a seat's window | the pointer is kept |

### A workspace switch keeps a pad's focus

DEC-253 needs no new mechanism (run node inq-7). `enter-context` skips any seat
whose active cell is an overlay cell, and a pad's cell is one. A seat focused
on a pad window keeps that focus across a switch. If the arriving context also
holds the window, the pad tier owns it (§ The display), so the occurrence in
the arriving context is not drawn. The obligation is a test for that case.

### Command helpers: pin becomes overlay

The command layer has helpers that mean "the keyboard is in an overlay" but
test for the pinned cell (`src/commands/commands.lisp`). They widen:

| today | becomes | used by |
|---|---|---|
| `keyboard-on-pin-p`: the focused cell is the pinned cell | `keyboard-on-overlay-p`: the focused cell is an overlay cell (`overlay-cell-p`) | `toggle-floating` |
| `with-pin-focus`: give the keyboard back to a pin that BODY took it from, when any shown cell still shows it | `with-overlay-focus`: give it back when the window still resolves (`showing-cell`) to the **same** overlay cell it was focused in, or to a cell that is not an overlay: the keyboard follows the window into the base, never into another overlay | `attach-window`, `detach-window`, `move-window`, the attach families |

The same-overlay test matters once there are two overlays. Today's helper
asks only whether some shown cell still shows the window, so after a move it
could follow the window into a different tier and take the keyboard there.
Following the window out of an overlay into the base is wanted: an unpinned
window the base presents keeps the keyboard (user ruling, 2026-12-15).

So `toggle-floating` on a pad window moves it into the current context, tiles
it there and focuses it, as on a pin (DEC-278). A pad shows no tree, so a tile
in the pad would be invisible. `attach-window` and its peers keep a pad's focus
as they keep a pin's.

A window can float in two overlays at once, the pin and a pad. Moving one
occurrence into the current context would leave the other overlay holding the
window above the base. The new tile would not be drawn, and `take-focus` would
put the keyboard in that other overlay. So `toggle-floating` refuses a window
that an overlay other than the one the keyboard is in also holds. It says
which overlay holds it, and changes nothing. The user removes the other
occurrence first. A pin today is the only overlay, so this case is new.

`focus-window` already focuses a window in any shown cell. A window that only a
hidden pad holds is refused, as one only the pinned context holds is. The
refusal now reads "only in a context outside the sequence". `focus-window`
does not summon the pad: summoning is the user's act, through a pad command.
A window that is also held by a shown cell, or by a sequence context, takes
the ordinary path: focused where it is shown, or in the context that becomes
current.

`toggle-pinned-focus` stays pin to base. From a pad window it goes to the pin.
It is a pin command, and the pad has its own toggle.

<!-- doctrine:section sec-05 -->
## Spawning into a pad: the window claim

REQ-017: toggling a pad whose window is absent spawns its command and shows the
window when it appears. Today every new window is adopted into the current
context: `adopt-new-windows` calls `place-in-context`, which consumes the
context's insertion hint, edits its tree and takes the primary seat's focus. A
place-then-move path would disturb the workspace before the window reached the
pad. So the window is **claimed** before placement and goes straight into the
pad (DEC-287).

### The claim

A claim is a one-shot promise: the first new window that matches it goes to a
named context as a float, and a callback runs once it is adopted. It is
generic, not pad-specific, so window rules (IMP-033) can reuse it.

```lisp
(defstruct (window-claim (:constructor make-window-claim
                             (key predicate context box callback deadline)))
  "A pending admission of one new window."
  (key nil :read-only t)        ; identifies the claim; one claim per key
  (predicate nil :read-only t)  ; (window) -> true when the window is the one claimed
  (context nil :read-only t)    ; where the window goes, as a float
  (box nil :read-only t)        ; its floating box, fractions of the padded area
  (callback nil :read-only t)   ; (window) -> anything, once, after adoption; or NIL
  (deadline nil :read-only t)   ; internal real time after which an unmatched claim expires
  (window nil))                 ; the window it matched, once matched
```

The WM gains `wm-window-claims`, oldest first, written only by `src/wm/claims.lisp`. The
exported surface:

```lisp
(defun add-window-claim (key predicate context box
                         &key callback (lifetime 10) (wm *wm*))
  "Claim the next new window PREDICATE accepts for CONTEXT, as a float at BOX,
replacing any claim under KEY; it expires LIFETIME seconds from now if no
window matches. Signals, storing nothing, when BOX is NIL or BOX-PROBLEM finds
a problem with it.")

(defun window-claim-pending-p (key &optional (wm *wm*))
  "True when a claim under KEY waits for a window: its context is still one of
WM's, and it is unmatched and not expired, or bound to a window that has not
closed and whose adoption has not completed.")

(defun remove-window-claim (key &optional (wm *wm*))
  "Drop the claim under KEY, if any.")
```

`lifetime` defaults to ten seconds, enough for a terminal or a music player to
open. Tests pass their own lifetime or deadline, and no test reads the
default.

The box comes from user config (§ Commands), so it is checked when the claim
is made, with the restart-state reader's box check (`box-problem`,
`src/model/restart-state.lisp`, exported for this), and a missing box is
refused too. A bad box therefore fails the command that launches, before anything is
spawned. Unchecked, it would fail inside adoption: `add-floating` signals, the
window stays new, and every manage sequence would retry and fail the same way.

`window-claim-pending-p` reads the window's closed mark and the context's
membership itself, so the launch check is right even when it runs before the
sequence reaps the closed window or sweeps the claim.

### Adoption with claims

`adopt-new-windows` gains a sweep before its loop and one step before ordinary
placement.

The sweep runs on every adoption, whether or not a window is new, so a dead
claim cannot outlive the sequence that could clear it. It drops:

- every unmatched claim whose deadline has passed (`expired-claims wm now`,
  with `now` passed in, so tests need no clock);
- every claim bound to a window that closed before its adoption completed, so
  the key can launch again;
- every claim whose context is no longer one of the WM's (`all-contexts`): a
  context closed after the claim was made. Its window, if it comes, is placed
  as any other.

Then, for each new window that no cell holds yet:

1. Find the window's claim: one already bound to this window, or else the
   **oldest** unmatched claim whose predicate accepts it. Bind it to the window
   first, so a retried adoption finds the same claim and no other window can
   use it. A predicate that signals counts as no match: the condition is
   reported through `call-guarded`, naming the claim's context, and the claim
   stays pending until it matches or expires (user ruling, 2026-12-15; RV-167
   F-2).
2. With a claim: give the window the claim's box (`(setf floating-box)`; a
   box belongs to the window), then append a new child for it to the claimed
   context's cell (`add-floating`, which requires the box). There is no seat
   and no focus.
   Without one: `place-in-context`, as today.
3. Greet the window and clear its new mark, as today.

After the loop, every claim whose window is now adopted is removed first.
Then each one's callback is called once, through `call-guarded`. A serious
condition a callback signals is reported and contained. It cannot stop the other callbacks or
the rest of the manage sequence, and it leaves no claim pending. The callbacks
run after the new marks clear, so none can make a window be adopted twice.

```mermaid
flowchart TD
  S[sweep: drop expired, closed-bound and context-gone claims] --> N
  N[each new window, in no cell] --> B{claim bound to it?}
  B -- yes --> A
  B -- no --> M{oldest matching claim?}
  M -- yes --> Bind[bind claim to window] --> A[box into claimed cell, add-floating, no focus]
  M -- no --> P[place-in-context current, as today]
  A --> G[greet, clear new mark]
  P --> G
  G --> C[after loop: remove adopted claims, then each callback, guarded]
```

Two claims can match one window, for example two pads that launch the same
application. The oldest claim wins. That is an arbitration rule, not a promise
about which launch produced the window: two indistinguishable clients can
open in the reverse of their launch order. Pads that must reliably receive
distinct windows need distinct predicates, such as distinct app-ids. The other
claim keeps waiting.

A claim counts as **pending** from registration until its window's adoption
completes, so a claim bound to a window whose adoption must retry still stops
a second launch (`window-claim-pending-p`). It stops being pending when its
callback runs, when it expires unmatched, when its window closes before
adoption, when its context leaves the WM, or when it is removed.

Matching happens at adoption only, against the app-id river has sent by then.
River sends a new window's initial app-id before `manage_start`
(`Window.zig:540`, ASM-006, river half verified). A client that sets its
app-id only after its first commit is not claimed and lands in the current
context. Phase 1 checks live that the intended launchers set it in time.

### A pad's claim

`show-pad` (§ Commands) registers the pad's claim when it launches. The claim is keyed by the pad. Its context is the pad, its box is
the pad definition's, and its callback is `pad-arrival`:

```lisp
(defun pad-arrival (pad window &optional (wm *wm*))
  "Settle WINDOW's arrival in PAD as a pad operation (WITH-PAD-DEPARTURES): when
PAD is still the shown pad, WM-PAD-SUMMONER's seat is live, and that seat's
keyboard is still on the window and cell the summon left it on, focus WINDOW
for that seat; otherwise request nothing.")
```

`pad-arrival` is exported from `orrery.wm`, for the pad commands in
`orrery.commands`, but not from the `orrery` facade: only those commands pass
it as a claim's callback. The claim records the launch, and the focus belongs to the
latest summon. This
covers the late-arrival cases:

| sequence | outcome |
|---|---|
| summon A (A is empty, so it launches), then summon B, then A's window opens | the window joins A, hidden. The workspace, the shown pad B and every seat's focus are unchanged |
| summon A (empty, so it launches), then the same seat clicks a base window before A's window opens | the window joins A, shown, with no focus request: the user has moved on, and typing is not interrupted |
| seat 1 summons A, which launches, and hides it; seat 2 summons A before the window opens | the window joins A, shown, and seat 2 gets the focus |
| the launch fails synchronously | the toggle removes the claim; the next toggle launches again |
| no window matches before the deadline | the claim expires; the next toggle launches again |
| hide or replace while the claim waits | the claim stays pending |

"The seat that last summoned it, and where that summon left its keyboard" is
state the two fields of § Pads and the shown pad do not hold. So the WM gains
a third, `wm-pad-summoner`, written only with the other two. It holds the seat
and where the seat's keyboard was when the summon settled: both values of
`keyboard-focus`, the window and its cell, read after the departure rules and
the summon's own focus request (the window nil when it is on none).
`pad-arrival` focuses the new window only while that seat's keyboard is still
on that window in that cell. A summon of an empty pad makes no focus request, so the seat's
keyboard stays where it was. If the user then focuses something else, a late
window does not take the keyboard from them.

| event | `wm-pad-summoner` |
|---|---|
| `summon-pad` | the summoning seat, and its keyboard's window once the summon settles |
| hide (`(setf pad-shown-p) nil`) | `nil` |
| show without focus (`(setf pad-shown-p) t`) | unchanged, so `nil` after a hide |
| restore | `nil` |

Clearing it on hide means a hide followed by a focus-free show cannot revive
an earlier summon's focus request. Only `pad-arrival` reads it, and it also
requires the seat to be live and its keyboard unmoved.

### `send-to-pad` keeps its own path

Sending an existing window is not an adoption. `send-to-pad` floats the window
first when it is a tile, then moves it with `move-to-context`, keeping the box
it was lifted with, as `pin` does (§ Commands).

<!-- doctrine:section sec-06 -->
## The dim

While the pad draws a window, everything below it is dimmed: by default a 20%
black wash over the current context and the pin, under the pad's windows
(DEC-288). The dim tells the user the pad is in front and the rest is
background.

### The dim is chrome of the pad tier

The dim is one chrome item, not a tier. It belongs to the pad tier, so the
per-tier chrome machinery of SL-029 decides when it is drawn and where it
stacks:

| property | value | why |
|---|---|---|
| key | `(:pad-dim)`, from `pad-dim-key`; a new chrome-key kind `:pad-dim` | one per display |
| origin and size | `(:screen x y)` and the output rect's width and height (`output-rect`) | the whole output, under bars and layer surfaces' gaps alike |
| picture | `((:fill 0 0 width height colour))` | one uniform fill |
| activation | `nil` | the input region is empty (`apply-input-region`), so a press passes through to what lies beneath |
| colour | style key `:pad-dim`, default `#x00000033`, checked by the colour validator in `make-style` and `style-with` | styleable, like every chrome colour |

`tier-chrome` adds the item to the pad tier's chrome when both hold:

- the tier is in `drawn-tiers`, so a fullscreen window in a lower tier, which
  river draws over everything, suppresses the dim along with the pad's other
  chrome (DEC-259);
- the tier's plan places at least one visible window, so an empty pad, or a
  pad whose window has not arrived yet, leaves the desktop undimmed.

`stack-operations` raises `:pad-dim` items first in a tier's stack. Only the
pad tier asks for one, so the dim sits above the pin and the current context
and below the pad's windows and their rings. The selection and swap outlines
are raised once, above every tier (`outline-operations`), so they stay above
the dim.

```mermaid
flowchart BT
  base["current context: tiles, floats, their chrome"] --> pin["pinned floats and chrome"]
  pin --> dim["pad-dim (raised first in the pad tier)"]
  dim --> pad["pad floats and rings"]
  pad --> out["selection / swap outlines"]
```

### The buffer: one pixel, scaled

A full-output `wl_shm` buffer is about 32 MiB at 4K and is uploaded whenever
it is drawn. A dim is one colour, so orrery sends one pixel and has the
compositor scale it:

- **Bindings.** Two protocols join orrery's dependencies:
  `stable/viewporter/viewporter` and
  `staging/single-pixel-buffer/single-pixel-buffer-v1`. The vendored
  cl-wayland-client generates both from the XML on the protocol search path,
  as it does `ext-workspace`. Both load (checked 2026-12-14).
- **Globals.** `connect` binds `wp_viewporter` and
  `wp_single_pixel_buffer_manager_v1` with `:if-absent nil`, onto two new WM
  slots. `release-global` sends each one's `destroy`. The river this project
  runs links wlroots' viewporter and single-pixel-buffer support (strings in
  the binary). That is indirect evidence; the live check below confirms it.
- **Buffer.** `prepare-buffer` branches: the dim item (key kind `:pad-dim`),
  with both globals bound, gets `create_u32_rgba_buffer`. Any other item, or
  either global absent, gets the `wl_shm` buffer it gets today. `free-buffer`
  already ignores the pool slots a single-pixel buffer leaves empty.
- **Colour.** The protocol takes premultiplied 32-bit channels. A style colour
  is straight `#xRRGGBBAA` (`src/model/style.lisp`), so each colour channel
  `c` is first multiplied by alpha `a`: `p = round(c × a / 255)`. Each 8-bit
  value `v` (`p`, or `a` for alpha) then becomes `v × #x01010101`. 20% black
  is `0 0 0 #x33333333`, and `#xFF000080` is red `#x80808080`, green and
  blue 0, alpha `#x80808080`.
- **Viewport.** The dim's surface gets a `wp_viewport` when its role is given,
  under the buffer's condition: both globals bound. Otherwise the dim is a
  full-size `wl_shm` buffer with no viewport. The viewport is made in
  `give-chrome-role`, which reads the item the chrome surface carries, and held
  in a new `chrome-surface` slot. `emit-buffer` sets its destination to the
  item's width and height before the attach. `destroy-chrome-surface`
  destroys the viewport before the surface. Damage is unchanged:
  `wl_surface.damage` takes surface coordinates, and with a viewport the
  surface's size is the destination's. A surface keeps its key for its life,
  and the globals are bound once, at `connect`, so the dim's surface never
  changes buffer kind and the viewport made with its role stays right.

The branch decides by the key, so only the dim takes it in this slice. Rings,
frames and outlines are one fill too (`rect-outline`), but moving them would
change every chrome surface. A reused surface whose picture switches between
one fill and more (a bar with and without its label) would then also need its
viewport made or dropped on each draw. A backlog item records that general
path (user, 2026-12-14).

### What is checked live

Two things the tests cannot show, checked in the phase that builds the dim:

1. The dim stacks as described and a press passes through it.
2. River scales a single-pixel buffer to the viewport destination on a WM
   shell surface. The wlroots source is not available locally to confirm this
   by reading.

If (2) fails, or the bindings or buffer path turn out hairy, the dim ships on
the `wl_shm` path, which needs no new code because it is today's chrome path.
A backlog item then records the single-pixel path (DEC-288's fallback, user,
2026-12-14). The fallback answers a scaling or buffer failure only. Both buffer
paths use the same empty input region (`apply-input-region`), so if (1)'s
press does not pass through, that is an input-region defect, investigated on
its own, and switching buffers would not fix it.

<!-- doctrine:section sec-07 -->
## Commands

The pad commands ship unbound in `src/commands/pads.lisp`, in
`orrery.commands` (DEC-289). They are `defcommand`s, so they join the command
table and the control socket, and run on the WM thread like every other
command. A pad's name is a typed `string` parameter. The user's config holds
only pad definitions and key bindings.

### A pad definition

`src` gives the user's config one macro and a table it fills: `*pads*`, the
pad definitions, empty by default. Both are exported, as `*resize-step*` is. A definition
is everything the pad primitives do not know about a pad (DEC-279, DEC-287):

```lisp
(defstruct pad-definition
  name            ; the pad's name: a context name
  match           ; (window) -> true for the pad's window; by default its app-id equals APP-ID
  box             ; where its window floats, fractions of the padded area;
                  ; by default *DEFAULT-PAD-BOX*, (1/5 1/5 3/5 3/5)
  spawn)          ; () -> anything: launch the application; by default (SPAWN COMMAND)

(defmacro define-pad (name &key app-id match box command spawn) ...)
```

In the user's `init.lisp`, in the style of XMonad's named scratchpads:

```lisp
(define-pad "term" :command "foot --app-id pad-term" :app-id "pad-term")
(define-pad "music" :command "spotify" :app-id "spotify" :box '(1/8 1/8 3/4 3/4))
```

A key runs a function of no arguments, so the user binds a pad command
through a closure, as for any command that takes an argument:

```lisp
(bind "Super+t" (lambda () (toggle-show-pad "term")))
```

A command naming a pad with no definition still works on the pad itself:
`send-to-pad` and `show-pad` find or make the pad by name (`ensure-pad`). Only
launching needs a definition. Tests bind `*pads*` to their own definitions,
each with its own box and a spawn function that records its calls; no test
reads the default box or the user's config (STD-001). `*pads*` and
`*default-pad-box*` are shipped defaults, so each gets a row in
`scripts/perturb-defaults.lisp`.

### The four commands

| command | does |
|---|---|
| `send-to-pad NAME` | float the focused window first when it is a tile, then move it from the context that shows it into pad NAME (`move-to-context`), as `pin` does. Reports `:moved` or `:detached` as `unpin` does (DEC-255). Never shows or hides a pad (DEC-282) |
| `show-pad NAME` | summon pad NAME for the current seat (`summon-pad`). When the pad is empty and has a definition, also launch into it (below) |
| `hide-pad` | hide the shown pad, keeping it current (`(setf pad-shown-p) nil`). Nothing when no pad is shown |
| `toggle-show-pad NAME` | `hide-pad` when NAME is the shown pad (`shown-pad`), unless that pad is empty, defined and has no claim pending: then `show-pad NAME`, which launches again (`pad-relaunchable-p`; user ruling, 2026-12-15, RV-167 F-3). Otherwise `show-pad NAME`, which replaces any other shown pad |

Launching into an empty pad: unless a claim under the pad is pending
(`window-claim-pending-p`), register one (`add-window-claim`, keyed by the
pad, with the definition's match and box and `pad-arrival` as its callback),
then call the definition's spawn function. If the spawn signals, remove the
claim and re-signal, so the next toggle launches again (DEC-287). The pad is
summoned before the launch, so the dim and the shown state are in place when
the window arrives.

`show-pad` launches as well as `toggle-show-pad`. That way the toggle is
`hide-pad` or `show-pad`, one press retries a failed or expired launch, and summoning an empty pad by name behaves
the same whichever command did it. DEC-287 names the toggle; making `show-pad`
share the launch is this design's choice.

```mermaid
flowchart TD
  T[toggle-show-pad NAME] --> Q{NAME is shown-pad?}
  Q -- yes --> RL{empty, defined, no claim pending?}
  RL -- yes --> S
  RL -- no --> H[hide-pad]
  Q -- no --> S[show-pad NAME]
  S --> E[ensure-pad NAME]
  E --> SU[summon-pad pad seat]
  SU --> EM{pad empty and defined?}
  EM -- no --> done[done]
  EM -- yes --> PC{claim pending?}
  PC -- yes --> done
  PC -- no --> C[add-window-claim] --> SP[spawn] --> done
  SP -. signals .-> R[remove-window-claim, re-signal]
```

### Departures on a send

A send is a pad operation under DEC-284. `move-to-context` runs the pad
departure rules (§ Focus) itself when its source or destination is a pad and
the move happened, `:moved` or `:detached`. A refusal (`nil`) and a move
within one context (`:unchanged`) change nothing, so they leave focus and
previews alone. `send-to-pad`, and `move-window` aimed at a pad, both get the
rules, and no macro is exported for the config to wrap.

`show-pad` launches, but the lower-level setters do not: a config that wants
to show a pad without launching calls `summon-pad` or `(setf pad-shown-p)`.

### What the commands use

The pad commands live beside the other commands, so they use what `pin` reaches
from the user's config without reaching: `move-to-context`,
`toggle-floating-in-context`, `cell-context`, `current-seat`,
`focused-window` and `float-focused-p`. `pin` and `unpin` stay in the user's
config; their placement is SL-029's, outside this slice.

The `orrery` facade exports `define-pad`, `*pads*`, `*default-pad-box*` and
the four commands, through `orrery.commands`' exports, which it re-exports
whole; and the pad primitives and the claim surface, which `t/layers.lisp`'s
curated facade list names. `pad-arrival` stays inside `orrery.wm`'s exports.

<!-- doctrine:section sec-08 -->
## Save and restore

Pads and their windows survive a restart. Which pad was shown does not: after
a restart there is no current pad and nothing is shown (DEC-285). Saving the
shown pad, with its repair rules and focus on restore, is SL-032. This is the
slice's last phase.

### The file needs no change

The snapshot already saves every context in `all-contexts`, overlays
included, each with its role, name and floating list (format 3). Reading takes
any role keyword. A pad is therefore already written and read back as a
context of role `:pad`. There is no format bump.

Two steps of restore lose it today, and both change.

### Partition keeps every pad

`partitioned-contexts` splits saved contexts into the sequence and the
overlays. Today it keeps the first `:pinned` and demotes everything else into
the sequence with a note: a second `:pinned`, or a role it does not know. A
saved pad would come back as a workspace.

| saved role | today | after |
|---|---|---|
| `:sequence` | sequence | sequence |
| first `:pinned` | overlay | overlay |
| second `:pinned` | demoted, with a note | demoted, with a note |
| `:pad` with a name | demoted as unknown | overlay, in file order |
| `:pad` with no name (nil or empty) | demoted as unknown | demoted, with a note |
| any other | demoted, with a note | demoted, with a note |

Demoting stays the repair for what cannot be an overlay (DEC-262: restore
repairs rather than refuses). A pad is found only by its name (DEC-279), and
`ensure-pad` refuses an empty one, so a nameless saved pad would hold its
windows where no command could reach them. As a workspace, they stay
reachable.

`partitioned-contexts` returns the pin and the pads apart, as
`(values sequence pin pads notes)`: the pin is the first context of role
`:pinned`, wherever it sits in the file. Nothing finds the pin by its position
in a list, so a hand-edited file that lists a pad before the pin still
restores the right pin.

### Install keeps every pad

`build-restore` builds the overlays and keeps the first as the pinned context.
`install-restore` sets `wm-overlays` to that pin alone, so built pads are
dropped. The built restore now carries the pin and the pads:

- `built-restore` replaces its `pinned` slot with `overlays`: the pin (the
  saved one, or a fresh empty one) first, then the pads in file order. The
  pin comes from `partitioned-contexts`' own pin value, not from the head of a
  list.
- `install-restore` sets `wm-overlays` to them.
- `build-restore` passes the pads to `built-focus` with the sequence and the
  pin, so the primary seat's focus history in a pad survives. After a
  restart, the first summon of a pad focuses its most recent window (DEC-283),
  as before the restart.
- `report-pinned-tiles` reports tiles in any overlay. An overlay draws no tiles
  (DEC-257), so a saved tile there is held but hidden, and the user is told.
- `wm-current-pad`, `wm-pad-shown-p` and `wm-pad-summoner` stay `nil`, and
  `wm-window-claims` is emptied. A claim made during the startup hold is
  dropped with the rest, which is accepted (user, 2026-12-14): its window, if
  it comes, is placed in the current context as any new window is, and the
  next toggle launches again.

```mermaid
flowchart LR
  F[saved contexts] --> P[partitioned-contexts]
  P -->|sequence| S[sequence]
  P -->|first :pinned, by role| O[overlays]
  P -->|every named :pad| O
  P -->|second :pinned, nameless :pad, unknown| D[demoted into sequence + note]
  O --> B[build-restore: pin, then pads]
  B --> BF[built-focus over sequence + pin + pads]
  B --> I[install-restore: wm-overlays = pin + pads]
```

A saved pad keeps its name, and the name is its identity (DEC-279). So
`toggle-show-pad "term"` after a restart finds the restored pad and its
windows, not a new empty one.

<!-- doctrine:section sec-09 -->
## Verification and impact

### Code impact

| path | change |
|---|---|
| `src/wm/context.lisp` | `:pad` role; `name-context` refuses to unname a pad; `ensure-pad`; `display-cells`, with `shown-cells` and `owned-windows` over it; `summon-pad`, `pad-shown-p` and its setter, `shown-pad`; `with-pad-departures` and the two rules; `pad-arrival`; `move-to-context` runs the departure rules when either context is a pad |
| `src/wm/wm.lisp` | WM fields `current-pad`, `pad-shown-p`, `pad-summoner`, `window-claims`, `viewporter`, `single-pixel-buffer-manager`; claims in `adopt-new-windows`; the dim in `tier-chrome`; `wm-overlays`' docstring |
| `src/wm/claims.lisp` (new) | `window-claim`, `add-window-claim`, `window-claim-pending-p`, `remove-window-claim`, `expired-claims`, and the claim lookup adoption uses |
| `src/wm/seat.lisp` | docstrings of `keyboard-focus` and `switch-occurrences` name the pad |
| `src/wm/drag.lisp` | `drag-finish` drops only on the cell stack the last render drew |
| `src/wm/chrome.lisp` | the dim's single-pixel branch in `prepare-buffer`, with the premultiplied colour; the dim surface's viewport (`give-chrome-role`, `emit-buffer`, `destroy-chrome-surface`) |
| `src/wm/restore.lisp` | `built-restore` carries overlays; install keeps every pad; `built-focus` over the pads; the tile report covers any overlay |
| `src/model/restart-state.lisp` | `partitioned-contexts` returns the pin and the named pads apart, and demotes a nameless pad |
| `src/model/plan.lisp` | `floating-order` extracted from `show-floating` |
| `src/model/chrome.lisp` | `pad-dim-key` and the `:pad-dim` kind; the dim item; `stack-operations` raises it first |
| `src/model/style.lisp` | the `:pad-dim` colour, default `#x00000033` |
| `src/commands/commands.lisp` | `keyboard-on-overlay-p`, `with-overlay-focus` and their callers; `toggle-floating`'s refusal of a window another overlay holds; `focus-window`'s refusal |
| `src/commands/pads.lisp` (new) | `pad-definition`, `*pads*`, `*default-pad-box*`, `define-pad`; `send-to-pad`, `show-pad`, `hide-pad`, `toggle-show-pad` |
| `t/layers.lisp` | the curated facade list gains the pad primitives and the claim surface (the commands' exports join it without a curated entry) |
| `src/session/session.lisp` | bind `wp_viewporter` and `wp_single_pixel_buffer_manager_v1` (optional); release them |
| `src/packages.lisp` | export the pad primitives (`ensure-pad`, `summon-pad`, `pad-shown-p`, `shown-pad`), `pad-arrival` and the claim surface from `orrery.wm`, and the primitives and claim surface (not `pad-arrival`) from `orrery`; export `pad-definition`, `*pads*`, `*default-pad-box*`, `define-pad` and the commands from `orrery.commands`; export `box-problem` from the model; use the two protocol packages |
| `orrery.asd` | the two protocol systems; `src/wm/claims.lisp`; `src/commands/pads.lisp`; `t/pads.lisp` in `orrery/tests` and `t/pads-headless.lisp` in `orrery/integration` |
| `scripts/perturb-defaults.lisp` | `:pad-dim` in the perturbed style; rows for `*pads*` and `*default-pad-box*` (STD-001) |
| `t/fixtures/wm.lisp` | a pad fixture beside `make-pinned-wm` (STD-003) |
| `t/tiers.lisp` | the stack with and without a shown pad, in place of the exact-two assertions |
| `t/pads.lisp` (new) | pads, the shown pad, summon focus, departures, claims, the pad commands |
| `t/restart-state.lisp`, `t/restore.lisp` | partition and install keep pads; focus history in a pad survives; the existing `partitioned-contexts` tests destructure the new `(sequence pin pads notes)` |
| test support: `t/commands.lisp`, `t/drag-session.lisp`, `t/headless.lisp`, `t/plan.lisp`, `t/shutdown.lisp`, `t/style.lisp`, `t/fixtures/{chrome,plans,requests,restore}.lisp`, `t/fixtures/config-homes/pads/orrery/init.lisp` | tests and fixtures the phases rewrote or extended (per phase in `notes.md`) |
| `t/chrome.lisp`, `t/chrome-applier.lisp` | the dim item, when it is made, where it stacks; the dim's single-pixel buffer and colour |

### Key tests

Each test states what is drawn or focused, not how (STD-002). Each supplies its
own pads, definitions and spawn functions (STD-001).

Pads and the display:

- a pad is found by name and made once; a name a workspace holds is refused,
  and the refusal leaves no unnamed pad
- a summoned pad's windows are drawn above the pin; a hidden pad's are not
  drawn, and it covers nothing below it
- while a pad is shown, a background workspace cell does not own a window the
  shown pad also holds; a hidden pad owns its floats even when the presented
  cell and the pin also hold them (`owned-windows`' two fallbacks)
- `name-context` refuses to remove a pad's name
- a window in both a shown pad and the current context is drawn once, in the
  pad; hiding the pad draws it in the context again
- sending a window to a hidden pad hides it, and leaves which pad is shown
  unchanged
- sending to the shown pad keeps the window drawn, now in the pad
- summoning B while A is shown hides A's windows without moving them
- a drop in the same drain as a summon is abandoned

Focus:

- a summon focuses the seat's most recent pad window, else the front float,
  which is the topmost float of the pad tier's composed plan; an empty pad
  requests nothing; the other seats keep their focus
- the seven departure cases of § Focus
- a workspace switch with a focused pad window keeps focus on it, including
  when the arriving context also holds the window (DEC-253)
- `toggle-floating` on a pad window tiles it into the current context and
  focuses it (DEC-278); on a window the pin also holds it is refused and
  changes nothing
- `attach-window` from a pad window keeps the keyboard on it
- `move-window` of a pad window into the pin does not leave the keyboard
  following it into the pin's tier
- a refused or same-context move into a pad leaves every seat's focus and
  preview alone

Claims and REQ-017:

- toggling an empty pad launches once, and the arriving window floats in the
  pad at the definition's box, focused; the workspace's tree, insertion hint
  and focus are untouched
- toggling again hides it, sending no close request for its window; toggling
  again shows the same window, and the spawn function was called once
- the shown pad's window is drawn over whichever context is current
- summon A, summon B, then A's window arrives: it joins A, hidden; B stays
  shown; no focus changes
- seat 1 launches A and hides it; seat 2 summons A; A's window arrives: seat 2
  gets the focus
- a spawn that signals leaves no claim, and the next toggle launches again
- an expired claim lets the next toggle launch again; a window arriving after
  expiry lands in the current context
- two matching claims: the older one takes the window
- a claim whose window must retry adoption still counts as pending, so a
  second toggle does not launch again
- a claim whose window closes before adoption completes is released, and the
  next toggle launches again, with no other window arriving in between
- a pad definition with a bad box refuses the toggle and spawns nothing
- a claim whose context was closed before its window arrives is dropped, and
  the window is placed in the current context
- a callback that signals is reported; the window stays adopted, the other
  callbacks run, and no claim stays pending
- summon an empty pad, focus a base window, then the window arrives: it joins
  the pad, shown, and the base window keeps the keyboard
- hide, then show without focus, then the launched window arrives: no focus
  request
- a retried adoption does not place the window twice
- `toggle-show-pad B` while A is shown shows B (DEC-289)

The dim:

- the pad tier asks for the dim only while it places a visible window, and not
  above a fullscreen window
- the dim is raised after the pin's stack and before the pad's floats; the
  selection outline stays above it
- the dim with both globals bound gets a single-pixel buffer; without them, a
  `wl_shm` buffer; a ring strip, also one fill, keeps `wl_shm`
- the dim's colour is premultiplied: a translucent non-black style colour
  (`#xFF000080`) gives red and alpha `#x80808080`
- a placed but invisible pad window does not ask for the dim
- each dim test supplies its own style, so none reads the shipped colour

Save and restore:

- pads and their windows come back with their names; no pad is shown
- a file that lists a pad before the pin restores the right pin
- a saved pad with no name comes back as a workspace, with a note
- after a restart, the first summon of a pad focuses its most recent window
  from before the restart
- a second `:pinned` and an unknown role are still demoted, with notes

### Checked live

- ASM-006: the intended launchers set their app-id before their first commit,
  so their windows are claimed
- the dim stacks and passes presses through, and river scales the single-pixel
  buffer (§ The dim)
- REQ-017's three criteria against the pad commands with a real terminal

### Done

The unit and integration suites green, `lint` with zero warnings (POL-001),
and the default-perturbation run green (POL-002).

### Reconcile owes

- SL-030 objective 2: the commands are in `src`, unbound, not the user's
  `init.lisp`; the user's config holds pad definitions and bindings (DEC-289,
  superseding DEC-286).
- SL-030 objective 3 and RFC-003 §6: "drawn once, in the topmost tier that
  holds it; its cell plan keeps it" (§ The display).
- RFC-003 §2.2: sending does not fill the slot (DEC-282). RFC-003 §2.5: summon
  focus is settled (DEC-283). RFC-003 §7: `toggle-floating` on a pad (DEC-278).
- SPEC-001 and the PRD-002 glossary: the stack has a pad tier.
- DEC-263: the pad departures (DEC-284; a note is already appended).

