<!-- doctrine:section sec-1 -->
## What changes, and where the boundary sits

Super+arrow moves the focus to the nearest window it can see. It passes over an inactive tab, whose window it cannot see, and over a minimised window's bar. Super+Alt+arrow, called **reach**, is a second directional focus that can also land on them:

- Landing on an inactive tab shows that tab active.
- Landing on a minimised window shows the window restored.
- Releasing Super or Alt focuses what reach landed on, restoring it if it was minimised.
- Escape, or any other way out, puts everything back: nothing was stored.

Super+arrow does not change. The Super+Tab switcher gains the same reach over minimised windows (section 6).

Reach is a pending gesture, the kind the switcher already is. A seat holds at most one, in its gesture slot, while its mode's keymap is up. The gesture is previewed by what the plan reads, not by anything stored, and it is committed only when the mode ends on release (`leave-mode :commit`). This design generalises the switcher's code to serve both gestures. It does not copy it.

```mermaid
stateDiagram-v2
  [*] --> Root
  Root --> Pending: reach-side finds a stop (enter *reach-keymap*)
  Root --> Root: reach-side finds no stop
  Pending --> Pending: reach-side steps from the candidate
  Pending --> Committed: Super or Alt released
  Pending --> Root: Escape, a click, the candidate moved, the display changed
  Pending --> Unresolved: the subject closes or dissolves
  Unresolved --> Pending: reach-side finds a stop from the focused window
  Unresolved --> Root: release, Escape, a click (nothing committed)
  Committed --> Root: restore the subject, focus its window
```

The diagram shows one seat's reach gesture. A fast tap, with Super or Alt released before the mode is up, goes from Pending to Committed at once (DEC-061). In Unresolved the mode is still up and the step is still in the gesture slot, but its subject no longer resolves, so nothing is previewed (section 4).

The boundary follows ADR-003 (Layered source: pure decisions below, thin protocol appliers above):

- **Pure, in `src/model`:** the reach pool, the step from an origin, the pending step value, and the unsuppressed forest the preview is evaluated from.
- **Thin, in `src/wm`:** the seat's gesture slot, commit and discard, the departure rules, and the plan inputs.
- **Commands, in `src/commands`:** `reach-left`, `reach-right`, `reach-up` and `reach-down`, the `*reach-keymap*`, and the shipped binding.

Out of scope: grouping (`group-*`) with the new stops, moving in layer order or among siblings over minimised windows (IMP-166 keeps both), pointer interaction (a press on a bar already restores), and glyphs for minimised state (IMP-118).

Terms used below:

- A **stop** is one place reach can land: a window's visible item, a tab, a minimised window's bar, or a minimised container's strip.
- A stop's **subject** is the item it stands for: a window, or a container.
- A stop's **window** is the window focused when the stop is committed.
- The **pool** is the list of stops one step chooses from.
- The **candidate** is the stop a pending gesture is on.

<!-- doctrine:section sec-2 -->
## The reach pool

### Stops

A step of directional focus chooses among **stops**. Today the candidates are `(window . rect)` pairs from two sources (`src/model/chrome.lisp`):

- `plan-item-rects`: the windows the picture shows, less the suppressed ones;
- `folded-container-rects`, under `:into-folds`: a folded container's strip, standing for one window (DEC-250).

`plan-neighbour` then works out which container a strip stood for, from the window it chose (`folded-answer`). One value now carries all three facts, for both kinds of directional focus:

```lisp
(defstruct (focus-stop (:constructor focus-stop (subject window rect &optional strip)))
  subject   ; the window or container the stop stands for (DEC-364)
  window    ; the window choosing the stop focuses
  rect      ; where the stop is, in the plan's screen coordinates
  strip)    ; the container whose shared tab bar the stop is a tab of, else NIL (DEC-391)
```

Super+arrow's pool is the same two sources as stops. A window's stop has the window as its subject. A strip's stop has its container as its subject, and its window is `bar-destination`'s. `plan-neighbour` returns the chosen stop's window, and its subject when that is a container, as the `folded` value it returns today. `folded-answer` goes. Super+arrow's behaviour and tests do not change.

### The reach pool

Reach's pool is built by one pure function:

```lisp
(defun reach-pool (plan owned history) ...)  ; => list of FOCUS-STOP, plan order
```

`owned` is the list of windows the cell owns, the suppressed ones included (`owned-windows`). `history` is the seat's stored history in that cell (`seat-owned-history`, read without the preview, section 3). The pool holds:

| Stop | Subject | Rect | Decision |
|---|---|---|---|
| a window the picture shows, through its placement or its own bar, a minimised window's bar included | the window | its item frame (`plan-item-frames`) | DEC-027, DEC-359 |
| a container's strip, folded or minimised | the container | the strip's box | DEC-250, DEC-359 |
| each child of a shown tab bar, the active one included | the child, a window or a container | its tab's box | DEC-359, DEC-367 |

The first two rows are Super+arrow's two sources without the suppressed-window filter that both apply (`src/model/chrome.lisp:493-529`). A minimised child is placed as a folded strip (`folded-along`, `bar-atop`, in `src/model/plan.lisp` and `src/model/rule.lisp`). So a minimised container's bar is a strip, and the second row covers it, without a mechanism of its own.

One kind of frame is dropped: a frame whose bar is a shared tab bar (`shared-title-bar`). That frame is the active tab's whole pane, and the active tab's own tab stands for it instead (DEC-367).

A window inside a minimised container has no bar of its own and no visible placement, so it never has a frame. It is reached through its container's strip. A minimised window inside an inactive tab is reached through that tab, as one stop (DEC-359).

When a tab bar's active child is a container, the windows it shows keep their own frames. Its tab is one more stop, for the container, beside them (section 3, "A container as the active tab").

### A stop's window

A reach stop's window is the window a press on the same box focuses (DEC-250's rule, DEC-359):

- a window subject is its own window;
- a container subject's window is the one of its open windows that the cell owns and the seat used last, else the first of them in tree order;
- a container with no such window is no stop.

The pool keeps a stop only when its window is one the cell owns (`owned`). A shared tab bar lists every child of its container (`bar-press-spans`), and `owned-plan` keeps the bar while any window under it is owned (`src/model/display.lisp:55`). So a tab whose window a pinned cell or a shown pad holds would otherwise be a stop in the cell it covers. A press keeps `bar-focus`'s answer as today; only the pool filters.

`bar-focus` (`src/wm/seat.lisp:296`) computes this today for a press. Its body moves into a pure function, and `bar-focus` calls it:

```lisp
(defun subject-window (subject owned history)
  "SUBJECT itself when it is a window; else the first of SUBJECT's OPEN-WINDOWS
that OWNED holds, most recent in HISTORY first; NIL when there is none."
  (if (container-p subject)
      (first (recent-first (owned-only (open-windows subject) owned) history))
      subject))
```

`open-windows` ignores the subject's own mark (`src/model/tree.lisp:317`). So a minimised container's window is one of the windows inside it that is not minimised in its own right. A container whose windows are all minimised in their own right has no window, and so no stop.

Super+arrow resolves a folded strip by another rule. `neighbour-on` takes `bar-destination`'s window through `strip-focus-window` (`src/model/tree.lisp:349`): the plan's active window when the cell lets it take the focus, else the first such window in tree order. A press takes the window used most recently. So for Super+arrow, a key and a press can already pick different windows, against DEC-250's rule. Reach follows the press. This slice leaves Super+arrow as it is, and ISS-055 records the mismatch.

### A tab's box

A tab's box exists today only as a press span, in the bar's own coordinates (`bar-press-spans`, `bar-press-regions`). One function answers each item's box in a placed bar, and both readers use it:

```lisp
(defun bar-item-rects (placed)
  "(item . rect) for each item of PLACED, a placed bar, that holds a column: a
title or strip's subject over the whole bar, a tab bar's children over their
tabs (TAB-SPANS). Screen coordinates."
  ...)
```

`bar-press-regions` subtracts the bar's origin to get the local boxes its press regions are built from, and keeps the items whose caption names a window, as it does today. The pool uses the rects as they are, and keeps the items with a stop window (`subject-window`). So a key and a press cannot disagree about a tab's box (DEC-359).

### Layer

A step offers only stops whose window is in the layer of the origin's window (`plan-layer`, DEC-188). A tile does not reach a minimised float's strip. The switcher reaches it (section 6).

### Example

A share-h root holds two items. `A` is a tab container with children `a1` (active), `a2`, and `a3` (minimised). `B` is a window minimised to a vertical bar:

```
(#S(focus-stop :subject a1 :window a1 :rect (0 0 200 24) :strip A)   ; active tab
 #S(focus-stop :subject a2 :window a2 :rect (200 0 200 24) :strip A) ; inactive tab
 #S(focus-stop :subject a3 :window a3 :rect (400 0 200 24) :strip A) ; minimised, inside a tab
 #S(focus-stop :subject B  :window B  :rect (600 0 24 800)))         ; minimised bar
```

`a1`'s pane, `(0 0 600 800)`, is not a stop.

<!-- doctrine:section sec-3 -->
## Stepping

### One step, over any pool

`plan-neighbour` (`src/model/neighbour.lisp`) does two jobs. It builds a pool and an origin, and it chooses from the pool:

1. Shrink the origin by the style's overlap allowance.
2. Keep the candidates whose centre is past the origin's centre towards the side (`beyond-p`).
3. Prefer those whose near edge is at or past the origin's far edge (`strict-p`).
4. Take the nearest centre, with ties going to the earlier candidate.

The choosing moves into a function of its own, over stops (section 2). `plan-neighbour` keeps building its pool and origin and calls it, so Super+arrow's behaviour and tests stay as they are. Reach calls the same function with its own pool:

```lisp
(defun step-towards (stops origin side style)
  "The first of STOPS nearest ORIGIN, a rect, towards SIDE, by the strict then
the beyond rule (DEC-018); NIL when none is past ORIGIN."
  ...)

(defun reach-step (plan pool subject window side)
  "The stop of POOL, built from PLAN, reached from SUBJECT towards SIDE; NIL when
none is. The origin is SUBJECT's stop in POOL, else WINDOW's own placement in
PLAN (WINDOW-ITEM-RECT). Stops standing for SUBJECT or for WINDOW are not
offered, nor are stops outside WINDOW's layer. From a stop with a strip, towards
a side along its bar's axis, the stops of that strip are chosen from first
(DEC-391)."
  ...)
```

Each caller removes its own origin before choosing, by one rule: a step never offers a stop that would commit to the window it starts from. `plan-neighbour` leaves out the stops of the run's windows, as it does today. `reach-step` leaves out the stops whose subject is its subject or whose window is its window.

### Where a step measures from

A step's origin is its subject's stop in the pool (DEC-360, DEC-370):

- With nothing pending, the subject is the focused window. A focused active tab measures from its tab. Any other window measures from its item frame, as Super+arrow does.
- With a step pending, the subject is the pending step's subject (section 4). When that subject no longer resolves, the subject is the focused window, as with nothing pending.
- A subject with no stop, such as a focused window covered by a zoom, measures from its window's placement, as `plan-neighbour` does today. With no placement there is no step.

Every step reads its pool from the cell's plan evaluated without the gesture's preview (DEC-366). This is the same evaluation `neighbour-on` already makes for each Super+arrow press, `fresh-plan`, so a reach step costs what a Super+arrow step costs. There is one difference: the inputs leave out the pending candidate's history raise and unsuppressed marks (section 5). It is then filtered to the windows the cell owns, the suppressed ones included (`owned-plan`, `owned-windows`). So every step sees the tabs and bars the user started from, in their stored state. A real change, such as a window opening, closing or reflowing, is seen at the next step (DEC-363). The preview's own reflow is not. The preview's camera is, because the camera is display state (section 5).

### Stepping along a strip

A step from a tab, towards a side along its bar's axis, chooses among the same bar's tabs first (DEC-391). It calls `step-towards` over the stops whose strip is the origin's, and over the whole pool only when that finds none. Across the bar's axis, and from a stop with no strip, it uses the whole pool.

Geometry alone does not keep a step in the strip. When the active tab is a container whose windows sit just under the bar, a window frame there can be nearer than the next tab:

```
 tab 1 (0..300)       │ tab 2 (300..600), active
──────────────────────┼────────────────────────────
                      │ [B][  ][  ]  ← windows inside tab 2's container
```

Right from tab 1, tab 2's centre is 300 pixels away and B's about 209, and both are strictly past tab 1. The strip comes first, so the step lands on tab 2.

Adjacent minimised bars share an edge and are not tabs, so they keep the geometric rule: along their container's axis the next bar is strictly past the origin and nearer than anything beyond the container (DEC-360). In the example of section 2:

| From | Side | Strictly past | Chosen |
|---|---|---|---|
| `a1`, focused (tab `0..200`) | right | `a2`, `a3`, `B` | `a2` |
| `a2` (`200..400`) | right | `a3`, `B` | `a3` |
| `a3` (`400..600`) | right | `B` | `B` |
| `a2` | left | `a1` | `a1` |

At the strip's end, the step leaves to the nearest stop beyond. Leaving a focused tab sideways or upwards is measured from its tab, not its pane, so the nearest-centre choice favours neighbours near the container's top (DEC-370).

**Fallback held, not built (DEC-370).** If leaving a tab that way proves odd in use, the origin of a tab stop becomes its tab along the strip's axis and its pane across it.

### A container as the active tab

Suppose a tab container's active child is a container `K`, and `k1`, a window inside `K`, has the focus. `k1` has a frame of its own, so it measures from that frame, not from `K`'s tab:

- Sideways, the step stays among `K`'s windows when there are any on that side, as Super+arrow does.
- Upwards from a window at the top of `K`, `K`'s tab is not offered: it stands for `k1`. The step lands on the outer tab whose centre is nearest `k1`'s, and sideways steps walk the strip from there. This tab may not be the one beside `K`'s, the nearest-centre trade-off DEC-370 accepts.
- From a sibling tab, `K`'s tab is a stop like any other. Its commit focuses `k1`.
- From `K`'s tab, `k1`'s frame is not offered, since `K`'s tab already stands for `k1`.

No rule of its own is needed, and a test pins the step up from `k1`.

### The first step and a fast tap

`reach-<side>` with nothing pending steps from the focused window. When it finds a stop, it starts the gesture there and enters `*reach-keymap*`. When it finds none, nothing happens: no gesture and no mode.

When Super or Alt is already up as the mode is entered (a fast tap), `enter-mode` leaves it at once and commits (DEC-061). So a quick Super+Alt+arrow focuses the stop next to the focus, and restores it if it was minimised. This needs no code of its own: commit (section 4) handles a gesture of one step the same way as a longer one.

<!-- doctrine:section sec-4 -->
## The pending gesture

### Two gestures, one slot

A seat's `gesture` slot holds a pending switch, `:selecting`, or nothing (`src/wm/seat.lisp`). It gains a fourth value, the pending step:

```lisp
;; src/model/switch.lisp, beside PENDING-SWITCH
(defstruct (pending-step (:constructor pending-step (subject cell)))
  subject   ; a window, or the id of a container (DEC-364)
  cell)     ; the cell the step was taken in
```

The step holds only what cannot be derived again (DEC-364). A window is held as itself. A container is held by its id, which survives the rebuilds a tree edit makes (`find-container`, `rebuild-container`). Every container of a cell's tree carries an id: `stamp-ids` runs on construction and on every tree write (`src/wm/cell.lisp:85`, `:127`).

**Assumption, checked in the first phase:** the containers inside floats carry ids too. If they do not, a container in a float is held by its float's window.

Everything else is derived on each read, never stored:

- **The subject as it stands now:** the window, or `find-container` over the cell's tree and floats.
- **The stop's window:** `subject-window`, section 2.
- **The next step's origin:** the subject's stop in the current pool, section 3.

A subject resolves only while the step's cell is shown and owns its window (`shown-cells`, `owned-windows`), checked at every read. Hiding the step's cell therefore ends a previewing step by the preview rule (DEC-284), and leaves an unresolved one unresolved (RV-258). A container subject's window is already chosen among the owned ones (`subject-window`). A window subject that another shown cell has come to hold, for instance a float moved into the pinned cell, no longer resolves, and the step is unresolved. That move need not pass through the departure rules: `move-to-context` captures departures only when a pad is at either end (`src/wm/context.lisp:968`). Commit reads the same resolution, so it never restores or focuses a covered occurrence.

A subject that no longer resolves gives no candidate.

### Reading the candidate

Most of the switch-only sites read only "the occurrence this gesture previews". One reader answers that for both gestures:

```lisp
(defun pending-candidate (seat &optional (wm *wm*))
  "The occurrence SEAT's pending gesture previews, resolved at every read, or NIL:
a switch's candidate window in the cell that shows it (SHOWING-CELL); a step's
subject resolved in its cell, and that subject's window (SUBJECT-WINDOW), chosen
by the seat's stored history."
  ...)
```

A container subject's window is chosen by the seat's stored history in the step's cell: `seat-owned-history` over `seat-stored-history`, through the history argument section 5 gives it. It cannot read `seat-history`, which reads `pending-candidate` and would recurse.

The window is not cached. DEC-364 derives it on every read. While a container stop is pending, each read of `seat-history` therefore computes the cell's `owned-windows`: membership of the shown cells' tiers, with no plan evaluated. A window stop costs nothing more than a switch does today.

`pending-candidate` keeps its name, but its meaning widens in two ways:

- It reads a step as well as a switch.
- It resolves the switch's window through `showing-cell`, not `focusable-cell`. Today `focusable-cell` rejects a window suppressed in the cell that shows it, so a minimised candidate resolves to nothing and raises nothing. The preview and commit of a minimised candidate (DEC-357, DEC-358) need it resolved. Focus elsewhere keeps `focusable-cell`: `take-focus` still refuses a suppressed window (DEC-328).

`seat-history`, `keyboard-focus` and the departure rules read `pending-candidate`, so they serve both gestures with no change of their own.

`active-cell` changes in one respect. Today it takes the candidate's cell as the seat's keyboard cell (DEC-264). It now does so only when the candidate is not suppressed there, and otherwise keeps the seat's stored cell. Without that guard, a candidate minimised in the pinned cell would move the keyboard into the pinned cell, onto its first open window, before release. The preview, the departures and commit still read the full candidate.

### The sites that change

| Site | Today | Now |
|---|---|---|
| `active-cell` | follows the candidate's cell | follows it only when the candidate is not suppressed there |
| `shown-focus` (new) | — | the pending candidate when it resolves, else `keyboard-focus`; read by the chrome and the raises (section 5) |
| `seat-pending` (new) | — | the seat's pending switch or step, or NIL |
| `pending-subject` (new) | — | what commit restores: the step's subject resolved in its cell, or the switch's candidate window |
| `seat-switch` | the pending switch | unchanged: the switch-only reader, for `step-switch`, the switcher's commands and its tests |
| `commit-switch` → `commit-pending` | stores the raised history and the active cell | first restores the candidate's subject when it is suppressed, then stores the raised history and the active cell as before |
| `drop-from-switch` | drops matching entries from a switch | unchanged: a step needs no drop (below) |
| `leave-mode` | calls `commit-switch` | calls `commit-pending` |
| `capture-departures`, `settle-departures` | read `seat-switch` | read `seat-pending` and `pending-candidate`; a step whose window changes across a write ends, as a switch does. A switch is captured even when its candidate does not resolve, so any write ends it, as today; a step is captured only while it resolves |
| `minimise-item` | drops windows it suppresses from a pending switch | drops nothing (DEC-363) |
| `end-gesture`, `enter-mode`, the gesture slot | docstrings name a switch | name any pending gesture |

DEC-361 named `seat-switch` and `drop-from-switch` among the renames. Both keep their names and stay switch-only (DEC-385):

- `seat-switch` stays as the switch-only reader, beside the new `seat-pending`. Three switch-only callers need a switch, not any gesture, and about eighty test sites read it. Renaming it would change the switcher's tests, which DEC-361 requires to stay unchanged.
- `drop-from-switch` has nothing to do for a step. A closed window leaves every cell before `forget-occurrences` runs (`reap-closed-windows`), so a window subject has no showing cell and no longer resolves, and a container subject derives its next open window. A dissolved container is not found. Derivation covers every case a drop would, and a drop keyed on the derived window would wrongly end a container step whose current window closed.

### Commit

`commit-pending` restores before it focuses, as `restore-last` does (DEC-345):

```lisp
(defun commit-pending (seat &optional (wm *wm*))
  (let ((candidate (pending-candidate seat wm)))
    (when candidate
      (let ((cell (occurrence-cell candidate))
            (window (occurrence-window candidate))
            (subject (pending-subject seat wm)))  ; the step's subject, or the switch's window
        (when (member window (cell-suppressed-windows cell) :test #'eq)
          (restore-item cell subject wm)
          (reveal-float window))
        ;; as COMMIT-SWITCH today
        (setf (seat-%focus-history seat)
              (effective-history (seat-%focus-history seat) candidate)
              (seat-%active-cell seat) cell)))))
```

- **A container stop** restores the container and the containers above it. The marks of windows minimised inside it are kept (`restore-item`, DEC-331), as a press on its bar does.
- **A window**, from a step or the switcher, restores the window and the containers above it, as `focus-window` and `restore-last` do (DEC-328, DEC-345).
- **A candidate that does not resolve** is committed as nothing. The gesture ends, and the focus is as it was before it (DEC-364).

`commit-pending` does not call `user-focus`. That function ends the gesture, and the gesture is already ending in `leave-mode`. The history raise is the focus write, as the switcher's commit is today (DEC-104, RV-133). `leave-mode` then forgets the sent focus, so the keyboard follows (DEC-129).

### Discard and mid-gesture changes

Every exit except release discards: Escape (Super+Alt+Escape, DEC-054), a click (DEC-132), a context switch, a display change. Nothing was stored, so nothing is undone.

| Change while pending | Switch | Step | Decision |
|---|---|---|---|
| the candidate closes, or no shown cell holds it | drops it and goes on | a window subject no longer resolves: unresolved (below) | REQ-067, DEC-363 |
| a container stop's current window closes | — | the container's next open window becomes the candidate | DEC-364 |
| the candidate moves to another cell, or the display changes | ends uncommitted | ends uncommitted | DEC-284 |
| the candidate is minimised (control socket, client) | stays the candidate, previewed restored | a window stop stays the candidate, previewed restored | DEC-357, DEC-358, DEC-363 |
| a container stop's current window is minimised | — | the container's next open window becomes the candidate, as when it closes | DEC-364, DEC-363 (user ruling, RV-262 F-1) |
| the step's container dissolves | — | unresolved (below) | DEC-364 |
| a container stop's window changes across a display write, such as a pad shown | — | ends uncommitted, by the preview rule | DEC-284 |
| other windows open, close or reflow | the candidate stays | the candidate stays; the next step reads the live pool | DEC-363, DEC-366 |

An **unresolved** step stays in the gesture slot with no candidate. Unresolved is not latched: the subject is resolved on every read, so a window that its cell owns again, for instance once the pinned cell that covered it is hidden, resolves again, is previewed again, and is committed on release. A closed window and a dissolved container never resolve again. Nothing is previewed and the mode stays up. Release commits nothing, so the focus is as it was before the gesture (DEC-363). Escape and a click end it as they end any gesture: `end-gesture` sees a gesture in the slot. A reach key starts afresh, as with nothing pending: it steps from the focused window in the current cell (section 3) and stores the new step in the slot, without entering the mode again. An unresolved step previews nothing, so the departure rules capture nothing for it, and a display change leaves it in place. A switch whose candidate does not resolve is still captured, so a write ends it, as today. Its own cell is used only to resolve its subject on each read, a lookup in the cell's tree and floats with no plan evaluated. Nothing measures in it or commits to it, so that is harmless. A switch whose last entry goes still empties the slot, as today.

<!-- doctrine:section sec-5 -->
## The preview

### What the plan reads

The switcher's preview has no chrome of its own. `pending-candidate` raises the candidate in `seat-history`, and the plan reads that history, so the candidate's tab is active and its layout is the focused one (REQ-067, DEC-264). The focus colour and the focused raise follow the window the display shows as focused, which is the candidate (`shown-focus`, below). A pending step is previewed the same way, through the same readers (section 4). For an inactive tab, that is all (DEC-356).

A minimised candidate needs one more input. Raising a suppressed window changes nothing on screen, because the plan skips it. So while the candidate is suppressed, the plan is evaluated from a forest with the candidate's subject unsuppressed (DEC-357, DEC-361). Here the forest is the cell's tree and floating list, the two things a plan is evaluated from.

```lisp
;; src/model/tree.lisp
(defun unsuppressing (tree floating subject)
  "(values tree floating) with the minimised mark of SUBJECT's occurrence and of
each container above it cleared: the set RESTORE-ITEM clears. TREE and FLOATING
themselves when none is set."
  ...)
```

`restore-item` (`src/wm/context.lisp`) walks the same lineage to clear the same marks, through the cell. The lineage walk is shared, so the two cannot drift apart: `restore-item` clears each item `unsuppressing` would.

### `plan-inputs` carries the forest

`plan-inputs` (`src/wm/wm.lisp`) is the only place a plan's inputs are chosen. It gains a sixth value, the forest, and a third optional argument, PREVIEW, that leaves out the preview. PREVIEW is positional, not a keyword: `&optional` beside `&key` is an SBCL style warning, which fails lint (POL-001, RV-252 F-1).

```lisp
(defun plan-inputs (wm &optional (cell (presented-cell wm)) (preview t))
  "(values area focus-history style camera stacking forest) ..."
  ...)
```

**With the preview** (every caller today):
- The forest is `unsuppressing` of the cell's forest when the primary seat's candidate is suppressed in this cell. Otherwise it is the cell's own forest.
- The focus history is the primary seat's history, less the windows suppressed in that forest, so the previewed candidate stays in it.

**Without it** (PREVIEW nil, reach's steps, DEC-366):
- The forest is the cell's own.
- The histories are read from the seat's stored history, with no candidate raised.

`evaluate-cell` and `replan` (`src/wm/cell.lisp`) take the forest as a positional argument after `stacking`, and stop reading `cell-%tree` and `cell-%floating` themselves. `replan`'s keywords come after it, so `(multiple-value-call #'replan cell (plan-inputs wm cell) :zoom …)` still reads. The callers that bind only the first values (`write-float-box`, `front-float`) do not change. `cell-plan-current-p` (`src/wm/drag.lisp`) compares the stored plan against the forest `plan-inputs` returns, the forest the plan is evaluated from. `fresh-plan` takes PREVIEW as its third optional argument and passes it through.

`seat-owned-history` takes the history it filters as an optional argument, defaulting to `seat-history`. `plan-inputs` passes `seat-stored-history` when PREVIEW is nil.

### The camera

A scrolling layout's camera is the cell's display state, not part of the gesture. Each replan stores the camera its plan chose (`replan`, `src/wm/cell.lisp:317`), and the next plan starts from it (`plan-inputs`). A preview shows the candidate focused, so it can scroll the camera to the candidate, as the switcher's preview does today.

That camera stays:

- A step's preview-free plan (section 3) starts from it, so each step measures in the view the user is looking at. That evaluation then follows the stored focus and clamps, as every plan does (`show-camera`), so the view it measures in can differ from the one it started from. A scroll moves every rect alike, so the stepping order barely changes.
- On cancel the view stays where the preview left it, as the switcher's does. The camera moves again only when the focused window is out of view, which brings that window back into view.

A separate preview camera, restored on cancel, was considered and not taken: it adds a camera lifecycle to the cell and changes how the switcher scrolls.

### The primary seat only

Plans are evaluated from the primary seat alone (`plan-inputs`, IMP-075). So only the primary seat's gesture is previewed, as the switcher is today. A second seat's step and switch still resolve, step and commit correctly, and only the preview is missing. That is IMP-075's to change, not this slice's.

### The keyboard while pending

The plan's history keeps a previewed minimised candidate, but `seat-focus-history` does not, since it filters by the cell's stored marks. `active-cell` does not follow a suppressed candidate (section 4), so the keyboard stays in the cell that had it. So while a minimised window is previewed, the keyboard stays on the window that had it, in that window's cell. The keyboard moves to the candidate only at commit, once the window is restored. An inactive tab's window is not suppressed, so it behaves as a switch candidate does today.

The window that had it is the committed focus: the stored cell's focus, not an earlier preview's. Suppose a switch first previews an open pinned window B, which takes the keyboard as switch candidates do today, and then moves to C, minimised in the pinned cell. The keyboard goes back from B to the committed focus A, and moves to C at release. A preview keeps no keyboard state of its own.

### The focus the display shows

The focus colour and the focused raise go to the window the display shows as focused. Today that is the keyboard's (`wm-desired-chrome`, `render`, `tier-focus`), and the two agree, because a switch candidate takes the keyboard. A suppressed candidate does not take it, so the two part. The display follows the preview:

```lisp
(defun shown-focus (seat &optional (wm *wm*))
  "(values window cell): SEAT's pending candidate when it resolves, else its
KEYBOARD-FOCUS. What the focus colour and the focused raise paint."
  ...)
```

`wm-desired-chrome` and `render` read `shown-focus` of the primary seat for the chrome and the raises. The chrome takes one focus, so the selection outline, drawn in the tree that holds that focus, follows it too. Sending the keyboard focus still reads `keyboard-focus`. With no gesture pending, or with an unsuppressed candidate, the two answer the same.

<!-- doctrine:section sec-6 -->
## The switcher

The Super+Tab switcher offers minimised windows too, previewed and committed as a reach step is (DEC-358). Its candidates stay window occurrences.

- **Offered:** `switch-occurrences` (`src/wm/seat.lisp`) keeps an occurrence whose cell is the one that shows its window (`showing-cell`), suppressed or not. Today it uses `focusable-cell`, which drops a suppressed one. The fallback for stale windows is unchanged.
- **Previewed:** a suppressed candidate resolves (section 4) and is shown restored (section 5).
- **Committed:** `commit-pending` restores the window and the containers above it, keeping its siblings' marks (DEC-331), then raises it as the switcher's commit does today. This matches `focus-window` and `restore-last` (DEC-328, DEC-345). The switcher never commits a container: its candidates are windows (DEC-364).
- **Kept when minimised:** `minimise-item` no longer drops the windows it suppresses from a pending switch, so a candidate minimised mid-switch stays and is shown restored (DEC-363). A window that closes, or that no shown cell holds, is still dropped by `forget-occurrences`.
- **`focus-last` unchanged:** it takes the second of the switcher's offers (`src/commands/commands.lisp:242`), and `take-focus` refuses a suppressed window. It now takes the second offer that may take the focus in its cell (`focusable-cell`), so it passes over a suppressed offer, and a stale one whose window no shown cell holds, and focuses the next open window.

Every existing switcher test keeps its assertions except five, which assert the behaviour DEC-357, DEC-358 and DEC-363 replace. Each is rewritten to the new rule:

- `the-switcher-leaves-out-suppressed-windows` (`t/seat.lisp:2571`): the switcher offers the suppressed window.
- `minimising-takes-its-windows-from-a-pending-switch` (`t/context.lisp:3064`): minimising leaves the switch's entries in place.
- `minimising-leaves-a-switch-the-window-another-cell-shows-open` (`t/context.lisp:3081`): checked, and kept if it still holds.
- `a-preview-ends-when-its-window-is-minimised` (`t/seat.lisp:2547`): minimising the candidate keeps it as the candidate. `pending-candidate` still answers it, and `commit-pending`, the one test caller of the renamed `commit-switch`, restores it and raises it. The keyboards follow section 5's rule: they stay off the candidate while it is suppressed.
- `a-window-minimised-where-it-is-shown-is-not-previewed-in-a-cell-it-covers` (`t/seat.lisp:2560`): the candidate, suppressed in the pins cell that shows it, resolves in that cell and is previewed restored there. It does not resolve in the base cell the pins cover.

One property test changes its oracle too. `no-suppressed-window-is-ever-chosen` (`t/properties.lisp:4161`) rejects every reader choosing a window suppressed in its cell, by the stored marks. It now holds each reader to its own rule:

- `:focus`, the keyboard, and every reader that shows no preview keep the stored-marks rule.
- `:cell-window` keeps the stored-marks rule too: it reads the cells' tiers (`focusable-tiers`) and the history, never a plan.
- `:switcher` and `:candidate` may choose a suppressed window. Each choice must be in the cell that shows its window (`showing-cell`). The switcher offers every suppressed window there, not only the candidate (DEC-358).
- `:switcher` alone may also offer a stale window no cell holds, in a shown cell that remembers it, as its fallback does. `:candidate` never answers a stale window: `pending-candidate` resolves only through `showing-cell`.
- The plan readers (`:active-leaf`, `:active-occurrence`, `:zoom`) are checked against the marks of the forest the plan was evaluated from. For the cell where the primary seat's candidate is suppressed, that is the reference forest `unsuppressing` answers. It clears the candidate's ancestors too, so an open sibling under the same minimised container may become active there.

Its coverage count of "suppressed candidates" counts trials whose candidate is suppressed in its cell, not trials whose candidate is NIL.

<!-- doctrine:section sec-7 -->
## Commands and the binding

`src/commands/commands.lisp` gains one directional function and its four side commands (DEC-362):

```lisp
(defun reach (side)
  "Step the current seat's reach towards SIDE: from the pending step's subject
when it resolves, else from the focused window. Start a pending step and enter *REACH-KEYMAP*
when none is pending; else move the pending step. Nothing when no stop lies
that way."
  ...)

(define-side-commands reach (side)
                      "Reach the tab, bar or window on the ~A side, restoring on release."
  (reach side))
```

`reach` is thin. It reads the cell, the owned windows and the stored history. It evaluates `(owned-plan (fresh-plan *wm* cell nil) owned)`, builds `reach-pool`, and asks `reach-step` for the next stop (sections 2 and 3). Then it writes the result:

- With nothing pending, it calls `enter-mode` with `*reach-keymap*` and a new `pending-step`, as `switch-window` enters the switcher.
- With a step pending, it stores a new `pending-step` in the gesture slot, without entering the mode again. From a resolved step the cell is the step's own; a step never changes cell. From an unresolved one it is the current cell, as with nothing pending (section 4).

Each of the four commands declares `*reach-keymap*` as its `entered-keymap`, so a fast tap is read correctly (DEC-061, section 3).

The keymap releases on either modifier. Its keys carry both modifiers, since a release keymap matches exactly. Escape arrives as Super+Alt+Escape (DEC-054).

Super and Alt are watched only through `watched-modifiers`: the `entered-keymap` trait before the mode is up, the mode's own keymap while it is. That function is one input to the seat's modifier mask, which only `reconcile-xkb-seats` computes and sends (DEC-377). Reach sends no watch and applies no mask of its own. `Super+Alt+MouseLeft` stays `drag-under-pointer` (DEC-378). It shares the modifiers with reach but not the key, so neither binding shadows the other.

```lisp
(defkeymap (*reach-keymap* :exit (:release "Super" "Alt"))
  ("Super+Alt+Left" reach-left)
  ("Super+Alt+Right" reach-right)
  ("Super+Alt+Up" reach-up)
  ("Super+Alt+Down" reach-down))
```

The root keymap ships the same four keys to the same commands. No other binding uses Super+Alt+arrow in the root keymap or the user's config. DEC-011 and DEC-030 still record it as `split-<direction>`, and are amended at reconcile.

`scripts/perturb-defaults.lisp` lists `("reach" "orrery.commands::*reach-keymap*")` among its `*keymaps*`, so the default-perturbation run empties it like every other shipped keymap (STD-001, POL-002).

<!-- doctrine:section sec-8 -->
## Code impact and verification

### Code impact

| Path | Change |
|---|---|
| `src/model/neighbour.lisp` | `focus-stop`; `step-towards` taken out of `plan-neighbour`, whose pool becomes stops and whose `folded` value comes from the chosen stop (`folded-answer` goes); `reach-pool`, `reach-step`, `subject-window` |
| `src/model/chrome.lisp` | `bar-item-rects`; `bar-press-regions` built from it; the reach pool's sources without the suppressed filter |
| `src/model/tree.lisp` | `unsuppressing`, sharing the lineage walk with `restore-item` |
| `src/model/switch.lisp` | `pending-step` |
| `src/wm/seat.lisp` | `seat-pending`; `pending-subject`; `pending-candidate` over both gestures, through `showing-cell`; `commit-switch` → `commit-pending`; `switch-occurrences` offers suppressed occurrences; `bar-focus` calls `subject-window`; `seat-owned-history` takes its history; docstrings of the gesture slot |
| `src/wm/mode.lisp` | `leave-mode` calls `commit-pending`; docstrings |
| `src/wm/context.lisp` | departures read `seat-pending`; `minimise-item` drops nothing from a gesture; `restore-item` shares the lineage walk |
| `src/wm/wm.lisp`, `src/wm/cell.lisp` | `wm-desired-chrome` and `render` read `shown-focus`; `plan-inputs` returns the forest and takes PREVIEW; `evaluate-cell` and `replan` take the forest; `fresh-plan` passes PREVIEW |
| `src/wm/drag.lisp` | `cell-plan-current-p` compares against the forest `plan-inputs` returns |
| `src/model/display.lisp` | a docstring names `shown-focus` |
| `src/commands/commands.lisp` | `reach`, `reach-<side>`, `*reach-keymap*`, four root bindings; `focus-last` skips offers that may not take the focus in their cell: suppressed or stale |
| `scripts/perturb-defaults.lisp` | a `*keymaps*` row for `*reach-keymap*` |
| `src/packages.lisp` | exports |

### Key tests

Most are pure, over literal plans built by the existing fixtures (`barred-plan`, `strip-plan`, `marked-plan`), with styles of their own (STD-001, STD-002, STD-003).

The pool and the step (`t/neighbour.lisp`):

- The pool of section 2's example is exactly its four stops; the active tab's pane is not one.
- A minimised container is one stop, standing for its most recently used open window. A container whose windows are all minimised in their own right is no stop.
- A minimised window inside an inactive tab is one stop.
- A container as the active tab is a stop beside the frames of the windows it shows.
- Each row of section 3's stepping table; at a strip's end the step leaves to the nearest stop beyond.
- Right from a tab, with the next tab an active container whose window frame under the bar is nearer, lands on the next tab (DEC-391); down from the same tab enters the pane.
- The first step from a focused active tab steps along its strip (DEC-370).
- Up from a window at the top of a container tab lands on the nearest outer tab, not on its own container's tab.
- A tile's step does not reach a minimised float's strip.
- Every existing `plan-neighbour` test passes unchanged.
- Property: for any placed bar, the entries of `bar-item-rects` whose item has a caption window (`bar-caption-window`), less the bar's origin, give the boxes of `bar-press-regions`.
- Property: `unsuppressing` clears the marks `restore-item` clears, for any tree and item.

The gesture (`t/seat.lisp`, `t/context.lisp`, `t/modes-headless.lisp`):

- Pending on an inactive tab, the plan shows that tab active; stored history and marks are unchanged.
- Pending on a minimised window, the plan shows it restored and focused, and the focus colour and the focused raise go to it; its mark is unchanged and the keyboard stays where it was.
- A switch from base A to an open pinned B, then to C minimised in the pinned cell: the keyboard goes A, B, A while pending, and C at release.
- A reach pending on base B, then B moved into the shown pinned cell from a background context: the step is unresolved and release commits nothing. Covered, then uncovered by hiding the pinned cell, then released: the step resolves again and release commits B in the base.
- `focus-last` with history A, suppressed B, open C in one shown cell focuses C.
- Stepping past a minimised window leaves it minimised.
- Release commits: a window is restored with its containers and focused; a container stop is restored with the marks inside it kept and its window focused.
- Escape, a click and a display change commit nothing.
- Each row of section 4's mid-gesture table.
- In an unresolved step, release commits nothing, Escape leaves the mode, and a reach key steps from the focused window without entering the mode again.
- A fast tap commits one step; with no stop, no mode is entered.
- A second seat's step commits correctly and leaves the primary seat's plan as it was.
- The switcher offers a minimised window, previews it restored and restores it on commit; minimising the candidate mid-switch keeps it.
- The switcher's other tests pass with their assertions unchanged; the five of section 6 and the property oracle are rewritten as it states.
- A switch onto a window minimised in the pinned cell, while the pinned cell remembers another open window, leaves the keyboard on the window that had it until release; commit and cancel both checked.
- A shared tab bar whose child's window a pinned cell holds offers no stop for that child in the covered cell.
- On a scrolling strip, a cancelled reach keeps the preview's camera while the focused window is still in view: a 0..100 view with A at 40..80 and the candidate B at 100..140, no margin; previewing B moves the camera from 0 to 40, and after cancel it stays at 40. When the preview scrolled the focused window out of view, cancel brings it back into view.

One river test (STD-005, STD-004): Super+Alt+arrow onto a minimised window's bar, then release, leaves that window restored and holding the keyboard. A unit test cannot show that river delivers the release and the focus. The test waits for the focus event, not for a time.

The default-perturbation run stays green with `*reach-keymap*` emptied (POL-002), and the build has zero warnings (POL-001).

### Records amended at reconcile

| Record | Amendment |
|---|---|
| DEC-011, DEC-030 | Super+Alt+arrow is `reach-<side>` |
| DEC-346 | a second directional family lands on minimised bars |
| DEC-263, DEC-284 | departures apply to any pending gesture |
| DEC-264 | the keyboard cell does not follow a suppressed candidate |
| DEC-360, DEC-361, DEC-367 | as amended by DEC-363, DEC-364, DEC-370, DEC-385, DEC-391 |
| DEC-363 | a step whose subject no longer resolves is unresolved, committing nothing, until it resolves again or the mode ends; a container stop re-derives its window (section 4) |
| SPEC-006, REQ-067 | the gesture slot and the preview contract hold for any pending gesture |
| DEC-250 | status, still `proposed` though SL-027 is done |
| IMP-166 | narrowed to moving in layer order and among siblings |
| ISS-055 | stays open: Super+arrow's strip rule |

