<!-- doctrine:section sec-1 -->
## What changes, and where the boundary sits

After a transition (a context switch, a hidden pad, a closed float, a window
switch) the keyboard or a pointer press can end up on no window, or on one the
screen does not suggest. Eight such defects are fixed by five small mechanisms.
Each stands alone: none needs another to be in place.

| mechanism | defects | what the user gets |
|---|---|---|
| what river was last told | ISS-041 | typing never goes to a window that is no longer shown |
| a fallback keyboard window | ISS-051 | a seat has a keyboard window whenever its context shows an open one |
| what a press hits | ISS-050, ISS-056 | a press acts on what is under the pointer, not on a tile beneath |
| an arrow onto a folded strip | ISS-055 | the arrow uses the pressing seat's own history, as a press does |
| the pending gesture | IMP-090, IMP-172, IMP-174 | one rule for what focus commands, steps and moves do to a window switch |

A *seat* is one river keyboard and pointer pair. Each seat has its own *focus
history*: the windows it focused, each in the cell (one context's layout) it
focused them in. A *folded strip* is the bar that stands for a container whose
windows are hidden. A *pending gesture* is a window switch or a reach step that
previews a window until its modifier is released.

The diagram shows where each mechanism acts in one manage sequence, the unit of
work river gives orrery.

```mermaid
flowchart TD
  drain["drain the mailbox<br/>commands and pointer presses run"]
  chrome["act-on-presses<br/>presses on bars"]
  fallback["remember-fallbacks (new)"]
  arrange["arrange<br/>plans follow the focus"]
  send["send-focus"]
  settle["settle-keyboards"]
  drain --> chrome --> fallback --> arrange --> send --> settle
  p1["press-site (new): what a press hits"] -.-> drain
  p2["neighbour-on: arrow onto a strip"] -.-> drain
  p3["pending gesture: end, step, move"] -.-> drain
  settle -. "keyboard-window and a held request, read by the next send-focus" .-> send
```

The solid path is the order within a sequence. The fallback comes before
`arrange` because plans depend on the focus: which tab is open, which zoom shows
and where a strip scrolls. The dotted edge at the bottom crosses sequences.

Outside the boundary: the layout rules, the switcher's look, a layer whose
windows are all minimised (IMP-236), presses on chrome by a second seat, and
what to do with windows that had the keyboard only briefly (IDE-020).

The design follows ADR-002 (the window manager thread owns all state), ADR-003
(decisions are pure functions in `src/model/`; `src/wm/` applies them) and
ADR-006 (a command is a transaction, so a command that signals an error also rolls
back a gesture it ended).

<!-- doctrine:section sec-2 -->
## What river was last told

**Now.** A seat's `sent-focus` is the window last sent with `focus_window`, or
NIL. `send-focus` sends only when the wanted focus differs from it.
`forget-sent-focus` stores NIL to mean "send again", but NIL also means "river
was asked for no window". So when the focus is forgotten and the seat then wants
no window, the two are equal and nothing is sent. The hidden window keeps the
keyboard.

**Target (DEC-478).** `forget-sent-focus` stores `:forgotten`, a value no focus
equals. `send-focus` then has three cases:

```lisp
(cond ((eq focus sent))                                 ; river has it already
      ((and (null focus) (eq sent :forgotten)
            (not (keyboard-on-window-p seat)))
       (setf (seat-sent-focus seat) nil))               ; nothing to clear
      (t …))                                            ; send, as today
```

The middle case protects a launcher. After an unlock over an empty context, a
`clear_focus` would make river take the keyboard from a launcher that has it. So
nothing is sent when there is nothing to clear:

```lisp
(defun keyboard-on-window-p (seat)
  "True when a window has SEAT's keyboard, or river holds a request that gives it
to one."
  (or (seat-keyboard-window seat)
      (window-p (seat-requested-focus seat))))
```

`keyboard-window` is what orrery believes river's keyboard is on. It is not enough
alone. Under a lock river holds a focus request and applies it at the unlock, and
`requested-focus` keeps that request until then. Take a window sent under a lock and
an exclusive layer surface that closes before the unlock. No window has the keyboard,
but the held request is about to give it to one. A switch to an empty context in the
unlock's sequence must send the clear, which replaces the request. A launcher loses
nothing by it: the held request would have taken the keyboard from it anyway.

`:restored`, set after a restart, stays a separate value. A new process does not
know which window river's keyboard is on, so it must always send.

**Boundaries.**

- A wanted window is always sent after a forget, as today (DEC-129).
- An ordinary change to no focus sends one `clear_focus`, as today: the old
  value is a window, not `:forgotten`.
- `requested-focus`, which `settle-keyboards` reads, is written only when something
  is sent, as today.
- A send that fails leaves `sent-focus` as it was, so it is tried again.

**Known cost.** SPEC-006 says `keyboard-window` decides nothing about what is
sent. That stops being true, of it and of `requested-focus`, and SPEC-006 is
revised at reconcile.

<!-- doctrine:section sec-3 -->
## A fallback keyboard window

**Now.** `keyboard-focus` reads only the seat's own history. A seat that focused
only a pad's window has no keyboard window once the pad hides, whatever the
context shows.

**Target (DEC-472).** A new step of `manage`, `remember-fallbacks`, runs after
`reap-removed-seats` and before `write-carried-boxes`. By then closed windows are
gone and presses have acted; `arrange` comes after it:

```lisp
(defun remember-fallbacks (wm)
  (dolist (seat (live-seats wm))
    (unless (keyboard-focus seat wm)
      (let* ((cell (presented-cell wm))
             (window (cell-window (wm-tiers wm) cell (seat-history seat wm))))
        (when window
          (remember-window seat cell window))))))
```

Both helpers exist. `cell-window` answers the window the cell's layout shows,
tiles first, and never a minimised one. Among floats its rule changes (below).
`remember-window` adds the window **last** in the
seat's history. Nothing else changes: with the window in the history,
`keyboard-focus`, the switcher and the selection commands all find it.

**Why last, not first.** The user ruled this on 2026-12-24 (DEC-472, amended). A
window that went out of sight gets the keyboard back when it is shown again. That
is what happens today when the seat remembers another window; first place would
make it depend on whether it does:

| only the float f was focused | hide the floats | show them again |
|---|---|---|
| fallback last (chosen) | a tile | f |
| fallback first | a tile | the tile keeps it |
| today | no window | f |

The cost is accepted. When the older window was minimised, not hidden, the
switcher later offers it before the fallback window.

**The topmost float.** With no open tile the fallback is a float. `layout-window`,
which `cell-window` asks, promises the topmost, but answers the last in stored
order. Floats are drawn by how recently the first seat used them, so a second seat
could type into a float hidden beneath another. `layout-window` now takes the
topmost float *as the plan draws it* (`drawn-floats`). In a group it answers the
active window (`active-leaf`). When a pin or a pad has taken that one, it answers
another visible window of the same group before it tries the next float down. Without
a plan, or when no float answers, the last in stored order is still the answer.

`focus-other-layer` and `toggle-pinned-focus` ask the same rule for a layer the
seat remembers nothing in, so they change too, to what their descriptions already
say.

**Why a step of `manage`, not a rule in `keyboard-focus`.** `keyboard-focus` is
read many times in a sequence and must stay a pure read. A fallback computed
there would also need its own handling in every reader of the history.

**Boundaries.**

- Only the presented cell gives a fallback. A pin or a pad never takes the
  keyboard by itself.
- A context with nothing open leaves the seat with no window, and `clear_focus`
  is sent.
- Every live seat gets its own fallback. A removed seat gets none.
- The write replaces the stored history, which voids a selection (DEC-083). A
  selection is read from the seat's focused window, so a seat without one had
  none to lose.
- The stored plan may be older than the change being handled. `cell-window`
  allows for that: a window that is gone or minimised is never its answer, and
  without a plan it answers the first open tile.

<!-- doctrine:section sec-4 -->
## What a press hits

This section is about a press with a modifier, on a window or a bar, that starts
a *swap* (carry the item) or a *resize*. A plain press on a bar has its own path
(`press-chrome`) and does not change.

### A float that closes (ISS-050)

**Now.** `drag-start-site` refuses a press while the cell shows a zoom (QUE-009).
It reads the zooms from the stored plan, which still holds a window that closed
earlier in the same sequence.

**Target.** `plan-without`, which takes windows out of a plan, takes their zooms
out too. `drag-start-site` reads the zooms from `(open-plan (cell-plan cell))`,
the plan less its closed windows, as it already does for the hit test.

`plan-without` has two other uses, and both gain from this. The display is composed
with it, and a drop reads its plan through it: a window that a higher tier covers
no longer leaves its zoom in the tier below.

A press as a *fullscreen* float closes still does nothing. The stored plan hides
every tile under it, so no tile was on screen. `grab-bar` keeps its check: river
names the bar that was on screen, and a bar beneath a zoom was not (inferred, not
tested).

### A folded strip in a float (ISS-056)

**Now.** `hit-tile` hits window frames only. A folded strip belongs to a
container, so a press there goes through the float to the tile beneath.

**Target (DEC-470).** `drop-site` already answers what a plan shows under a
point, bars included, topmost float first; drops use it. Every float minimised to its bar
shows a strip, whatever its container's rule (probed), so one test covers both bars. A press gets a thin
reader over it, beside it in `src/model/drop.lisp`:

```lisp
(defun press-site (plan point)
  "(values window strip): the window a press at POINT acts on in PLAN, and the
folded container whose strip in a float is there, or NIL. …"
  (multiple-value-bind (caption placed item) (drop-site plan point)
    (if (and placed
             (eq :strip (bar-kind (placed-bar-bar placed)))
             (container-p item)
             (eq :floating (plan-layer plan item)))
        (let ((float (child-item (holding-entry (plan-floating plan) item))))
          (values (find-if (lambda (window) (plan-placement plan window))
                           (cons caption (append (item-windows item)
                                                 (item-windows float))))
                  item))
        (hit-tile plan point))))
```

The window is the strip's caption window when the plan still holds it. A press reads
the plan less its closed windows, but the caption is chosen from the container, which
keeps a window that closed earlier in the sequence. A drag that starts on such a window
ends at once. So the next choice is an open window of the group, then one of the float.
One always exists, since a float with no window left is not in the plan.

Everything but a container's strip in a float is still `hit-tile`'s answer. In
particular a swap press on a tab keeps carrying the window shown, and a strip
among the *tiles* still takes no such press. `hit-tile` itself does not change.

`drag-start-site` calls `press-site` and answers the strip as a fifth value.
`grab-site` passes it to `site-drag`, which decides:

| press on the strip | float open | float minimised to its bar |
|---|---|---|
| swap | carries the whole float | carries the whole float |
| resize | moves the float's own edge at the pointer | nothing |

- **Swap** needs no new code. `carried-item` already answers the whole float for
  any window in it.
- **Resize** takes its edges from a new function beside `grow-edges` in
  `src/model/drag.lisp`:

```lisp
(defun float-edges (plan window point)
  "The sides of the box of the float that holds WINDOW which a resize grabbed at
POINT, on a strip in it, moves (GRID-EDGES over the float's outline); NIL when the
float is minimised."
  (let* ((entry (holding-entry (plan-floating plan) window))
         (outline (and (not (minimised-p entry))
                       (plan-container-entry plan (child-item entry)))))
    (and outline (grid-edges point (container-entry-rect outline)))))
```

`grid-edges` is the rule every resize uses: the outer thirds of the outline pick
its sides, and a corner picks two. The sides are plain keywords, so the existing
`:grow` drag moves the float's box and never a divider inside it. The pressed
window's own rect cannot serve, since windows in a folded group have no height.

**Boundaries.**

- The test for "minimised" asks about the float, not the pressed window. A
  minimised group's strip nested in an open float still resizes the float.
- The press focuses the window `press-site` answers, normally the one the strip is
  captioned with, as a plain hold does (`grab-bar`). That can open the group; the drag goes on, since it moves only
  the box. A minimised window is refused the focus and the drag still starts.
- When every window of the group closed in the same sequence, a resize goes on. A
  swap ends if the float's container goes with the group, since the item it carries
  is gone.
- The strip is found per float, topmost first, so a strip under another float is
  not hit.

<!-- doctrine:section sec-5 -->
## An arrow onto a folded strip

**Now.** `neighbour-on` finds the strip an arrow reaches, then asks
`strip-focus-window` which window to focus. That starts from the plan's active
window, and the plan is made from the primary seat's history. A second seat's
arrow so follows the first seat's history.

**Target (DEC-474).** `neighbour-on` asks `subject-window`, the rule a press on a
bar uses, with the seat's own history:

```lisp
(values (if folded
            (subject-window folded focusable
                            (seat-owned-history (current-seat) cell))
            window)
        folded)
```

`focusable` holds only windows the cell owns that are not minimised. So the arrow
stays in its layer and skips minimised windows (DEC-328). A strip whose windows a
pad or the pins all cover is already left out of the plan the arrow measures, and
the arrow goes on to the window beyond. This is DEC-250's one exception: a press on
that strip does enter the higher layer.

**`strip-focus-window` is retired.** Its other caller, `sibling-step` in
`src/model/selection.lisp`, becomes
`(subject-window sibling owned windows)`. The unit suite passes with both changed
(probed). `subject-window` stays in `src/model/neighbour.lisp`. That file loads after
`selection.lisp`, so the call is a forward one.

`group` also calls `neighbour-on`. It uses the strip's container, not the window
chosen in it, so its result does not change.

<!-- doctrine:section sec-6 -->
## The pending gesture

One rule covers the three defects: **a pending gesture lasts while its preview
stays where it was; a focus command, a click, a context switch or cancel ends it
uncommitted.** A command that moves no focus, such as `toggle-maximized`, acts on the
preview and leaves the gesture pending.

```mermaid
stateDiagram-v2
  [*] --> Pending: switch-window, reach
  Pending --> Pending: a step, onto a window that can be shown
  Pending --> Committed: the modifier is released
  Pending --> Discarded: a focus command
  Pending --> Discarded: the previewed window moves to another cell
  Pending --> Discarded: a click, a context switch, cancel (as today)
  Committed --> [*]
  Discarded --> [*]
```

The three changes are the self-loop and the first two edges to Discarded.

### Focus commands (IMP-090, DEC-463)

**Now.** `focus-next`, `focus-previous`, `focus-last`, `focus-other-layer`,
`toggle-pinned-focus` and directional focus write the history under the preview,
so the keyboard does not move.

**Target.** Each ends the pending gesture first, then measures from the committed
focus. With tiles a b c d, the focus on a and b previewed, `focus-next` goes to b.
A command that then finds no target has still ended the gesture.

`end-gesture` cannot do this. Selection-mode is a gesture too, and it stays up while
these commands stay in one cell. A command that takes the keyboard to another cell, as
`focus-other-layer` does on reaching a pin, ends it through `take-focus`. Both are as
today (SPEC-003). So `src/wm/mode.lisp` gains a narrower function:

```lisp
(defun discard-pending (seat)
  "Leave SEAT's mode when it serves a pending switch or step, uncommitted; leave
selection-mode and any other mode up."
  (when (seat-pending seat)
    (leave-mode seat)))
```

The commands reach it through one helper in `src/commands/commands.lisp`,
`focusing-seat`: the current seat, its pending gesture discarded. Each command
binds its seat with that, before it reads the focused window.

`focus-sibling` does the same, before its test for a focused float. That removes
its early return with the switch still up. Its `end-gesture` stays after the test:
a sibling step on a tile leaves selection-mode, and on a float does nothing.

### A step (IMP-172, DEC-479)

**Now.** A step can land on a window whose tier was hidden since the switch
began. It previews nothing.

**Target.** `switch-step` takes a predicate and goes on in its direction to the
next candidate it accepts, for one circuit at most. With no other, it answers a
switch at the same place. It stays pure:

```lisp
(defun switch-step (switch direction &optional (offered-p (constantly t))) …)
```

`step-switch` takes the WM, `*wm*` by default, and passes "this window is not closed,
and some shown cell holds it" (`window-closed-p`, `showing-cell`). A closed window stays
in its cell until the mailbox has drained. A step back onto one would move forward
again when it is removed, to where the step began. Without a WM every candidate is accepted, as
`pending-candidate` already reads the snapshot unfiltered then. The candidate list
is not changed, so a layer shown again mid-switch is offered again.

### A move to another cell (IMP-174, DEC-363)

**Now.** The departure rules (`with-departures`) end a gesture whose preview
changed window or cell. A move runs them only when a pad is at either end, through
`with-pad-departures`. So `pin` with the pins hidden slides the switch to the next
window, and with them shown keeps it.

**Target.** The macro runs them when either end is an *overlay*, a pad or the
pins, and is renamed `with-overlay-departures`; `src/wm/departures.lisp` names it in a
comment. Its condition becomes
`overlay-context-p` of the destination or the source. That is the whole change:
`pin`, `unpin` and `move-window` all go through the three functions it wraps
(`move-window-to-context`, `move-float-to-context`, `detach-held`). It covers
every seat, so a second seat's preview of the moved window ends too.

**Boundaries.**

- A gesture previewing some other window is kept.
- `unpin` from hidden pins keeps a gesture that previews the same window's tile: the
  preview stays where it was.
- A move between two ordinary contexts is unchanged: the window leaves the
  display, and the switch drops it and goes on.
- A reach step ends too when a move into the pins covers its window, as it does
  when a pad covers it. Today the step stays pending, previews nothing, and works
  again if the pins are hidden before the modifier is released. This takes a window
  held by two contexts, one of which sends its copy to the pins during the step. It
  follows from DEC-284's preview rule, which this change runs for the pins. A step
  that stops resolving outside such a move stays pending (DEC-364).
- `toggle-floating` on a window of the current context does not change its cell, and
  already ends the commanding seat's switch. On a pin or a pad's window it moves the
  window into the current context through `move-window-to-context`, so the rule
  above covers it. The command itself is not touched.

<!-- doctrine:section sec-7 -->
## Code impact and verification

### Code

| path | change |
|---|---|
| `src/wm/seat.lisp` | `:forgotten`; the cases of `send-focus`; `keyboard-on-window-p`; `remember-fallbacks` |
| `src/wm/wm.lisp` | `manage` runs `remember-fallbacks` before `arrange` |
| `src/wm/mode.lisp` | `discard-pending`; `step-switch` takes the WM |
| `src/wm/membership.lisp`, `src/wm/departures.lisp` | `with-overlay-departures`; the comment that names it |
| `src/wm/drag.lisp` | `drag-start-site`, `grab-site`, `site-drag` carry the strip; zooms from the open plan |
| `src/model/display.lisp` | `plan-without` drops the zooms of the windows it removes; `layout-window` answers the topmost float as drawn |
| `src/model/drop.lisp` | `press-site` |
| `src/model/drag.lisp` | `float-edges` |
| `src/model/switch.lisp` | `switch-step` takes a predicate |
| `src/model/tree.lisp`, `src/model/selection.lisp` | `strip-focus-window` goes; `sibling-step` asks `subject-window` |
| `src/commands/commands.lisp` | `focusing-seat` and its callers; `neighbour-on` |
| `src/packages.lisp` | exports to match |
| `docs/contexts.md`, `docs/keys.md`, `docs/pointer.md` | the fallback, the focus commands during a switch, and presses on a strip in a float |

### Existing tests that change

Each states behaviour a decision reverses. The list comes from running the unit
suite over all the prototypes loaded together.

| test | why |
|---|---|
| `the-keyboard-follows-focus-and-contexts`, `the-keyboard-follows-layer-surfaces-and-the-lock` | rows that name ISS-041, and one clear after an unlock |
| `a-seat-without-focus-sends-nothing-after-its-sent-focus-was-forgotten` | ISS-041's behaviour, marked as wrong. It becomes one clear; its setup must settle the focus it sent |
| `another-layer-answers-an-open-window` | expects the last stored float where it says the topmost |
| `the-keyboard-follows-the-primary-seat-when-it-changes` | the second seat now has a fallback window |
| `a-sibling-step-while-the-switcher-previews-a-float-leaves-the-switch-pending` | DEC-463 |
| `focus-other-layer-while-the-switcher-previews-a-float-leaves-the-preview-in-place` | DEC-463 |
| `pinning-a-previewed-window-into-shown-pins-keeps-the-preview` | DEC-363 |
| `a-window-pinned-while-it-is-the-candidate-has-the-keyboard-as-a-pin-both-cells` | DEC-363 |
| `cancelling-a-switch-restores-the-earlier-focus-both-cells` | DEC-363: its setup moves the candidate into the pins |
| `a-move-between-contexts-keeps-a-pending-candidate-still-shown-both-cells` | DEC-363 |
| `a-covered-step-resolves-again-when-uncovered` | covers the step by a move into the pins; needs another way to cover it |
| `strip-focus-window-answers-the-window-a-strips-press-focuses` | its function is retired |

`a-window-maximised-and-pinned-leaves-the-base-unzoomed` does **not** change. The tests in
`t/pads.lisp` named after `with-pad-departures` are renamed with the macro.

### New tests

Each defect's probe becomes a failing test first. Decisions are tested as pure
functions where one exists; the rest run a manage sequence over the fixtures
(STD-002, STD-003).

- **Sent focus:** a refocus and a switch to an empty context in one sequence send
  one clear; after an unlock over an empty context, with no keyboard window and no
  held request, nothing is sent. The restore matrix's row for a window request held
  under a lock and an exclusive surface, with no window wanted, sends one clear.
- **Fallback:** rows for hiding a pad, minimising the only remembered window and
  entering an unvisited context, for both seats; all minimised leaves none; hiding
  and showing the floats returns the keyboard to the float; the switcher offers the
  fallback window. With no open tile and two overlapping floats whose drawn and stored
  orders differ, a second seat gets the one on top; so too when the top one is a group,
  and when a shown pin holds that group's active window.
- **Closing float:** a swap press as a maximised float closes takes the tile
  beneath; as a fullscreen one closes, nothing.
- **Strip in a float:** `press-site` on a strip, a tab, a title, a tiled strip and a
  strip under another float; `float-edges` for a strip along the top and the
  bottom, for a nested minimised group and for a minimised float; one session test
  each for swap and resize. Two more run `manage` with the caption window closing just
  before the press: the drag is still running at the end of the sequence.
- **Arrow:** the second seat's arrow follows its own history; an arrow passes over a
  covered strip to the window beyond.
- **Focus commands:** one table over all of them, from a pending switch and from a
  reach step, with and without a target; one over selection-mode, which stays up within
  a cell, ends when the keyboard crosses to a pin, and ends on `focus-sibling` from a
  tile but not from a float.
- **Step:** `switch-step` with a predicate, both ways, wrapping, and with nothing
  else accepted. One runs `manage`: with a b c d and c previewed, b closes just before
  a step back, which reaches a.
- **Move:** `pin`, `unpin` and `move-window` with the pins shown and hidden, by the
  previewing seat and by another; an unrelated preview is kept.

**On a real river (STD-005):** one test, modelled on
`empty-context-takes-the-keyboard`. In one sequence it refocuses the window and
switches to an empty context, then types. The window must not get the text. That
river leaves the keyboard on a hidden window is inferred from its source. If the
test passes before the fix, river does not show the difference; the test is then
dropped and the finding recorded.

The slice ends with `just gate`, `just integration` and `just perturb` green
(POL-001, POL-002). No test reads shipped configuration (STD-001).

### Left for reconcile

SPEC-006 (what `send-focus` reads), SPEC-003 (the departure rules at the pins; the
fallback) and REQ-050 ("or with focus cleared") no longer describe the behaviour.
DEC-008, DEC-129 and DEC-263 need checking against it.

