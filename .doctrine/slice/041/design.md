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
  Pending --> Root: Escape, a click, the candidate gone, the display changed
  Committed --> Root: restore the subject, focus its window
```

The diagram shows one seat's reach gesture. A fast tap, with Super or Alt released before the mode is up, goes from Pending to Committed at once (DEC-061).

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
(defstruct (focus-stop (:constructor focus-stop (subject window rect)))
  subject   ; the window or container the stop stands for (DEC-364)
  window    ; the window choosing the stop focuses
  rect)     ; where the stop is, in the plan's screen coordinates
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

`bar-press-regions` subtracts the bar's origin to get the local boxes its press regions are built from. The pool uses the rects as they are. So a key and a press cannot disagree about a tab's box (DEC-359).

### Layer

A step offers only stops whose window is in the layer of the origin's window (`plan-layer`, DEC-188). A tile does not reach a minimised float's strip. The switcher reaches it (section 6).

### Example

A share-h root holds two items. `A` is a tab container with children `a1` (active), `a2`, and `a3` (minimised). `B` is a window minimised to a vertical bar:

```
(#S(focus-stop :subject a1 :window a1 :rect (0 0 200 24))    ; active tab
 #S(focus-stop :subject a2 :window a2 :rect (200 0 200 24))  ; inactive tab
 #S(focus-stop :subject a3 :window a3 :rect (400 0 200 24))  ; minimised, inside a tab
 #S(focus-stop :subject B  :window B  :rect (600 0 24 800))) ; minimised bar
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
PLAN (WINDOW-ITEM-RECT). SUBJECT's own stops are not offered, nor are stops
outside WINDOW's layer."
  ...)
```

Each caller removes its own origin before choosing. `plan-neighbour` leaves out the stops of the run's windows, as it does today. `reach-step` leaves out only the stops whose subject is its subject. A stop for another subject that stands for the same window stays, such as a container's tab when its window has the focus. That stop is a waypoint, as the next subsection shows.

### Where a step measures from

A step's origin is its subject's stop in the pool (DEC-360, DEC-370):

- With nothing pending, the subject is the focused window. A focused active tab measures from its tab. Any other window measures from its item frame, as Super+arrow does.
- With a step pending, the subject is the pending step's subject (section 4).
- A subject with no stop, such as a focused window covered by a zoom, measures from its window's placement, as `plan-neighbour` does today. With no placement there is no step.

Every step reads its pool from the cell's plan evaluated without the gesture's preview (DEC-366). This is the same evaluation `neighbour-on` already makes for each Super+arrow press, `fresh-plan`, so a reach step costs what a Super+arrow step costs. There is one difference: the inputs leave out the pending candidate's history raise and unsuppressed marks (section 5). It is then filtered to the windows the cell owns, the suppressed ones included (`owned-plan`, `owned-windows`). So every step sees the tabs and bars the user started from, in their stored state. A real change, such as a window opening, closing or reflowing, is seen at the next step (DEC-363). The preview's own reflow is not.

### Stepping along a strip

Adjacent tabs share an edge, and so do adjacent minimised bars. Along the strip's axis, the next entry is therefore strictly past the origin and nearer than anything beyond the container (DEC-360). In the example of section 2:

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
- Upwards from a window at the top of `K`, the nearest stop is `K`'s tab. That stop's window is `k1`, so the preview shows nothing new, and a commit there focuses `k1` again.
- From `K`'s tab, sideways steps walk the outer tab strip, as from any tab.

So a window inside a container tab reaches the outer strip in two steps: up to its container's tab, then along. This follows from the rules above without a rule of its own, and a test pins it.

### The first step and a fast tap

`reach-<side>` with nothing pending steps from the focused window. When it finds a stop, it starts the gesture there and enters `*reach-keymap*`. When it finds none, nothing happens: no gesture and no mode.

When Super or Alt is already up as the mode is entered (a fast tap), `enter-mode` leaves it at once and commits (DEC-061). So a quick Super+Alt+arrow focuses the stop next to the focus, and restores it if it was minimised. This needs no code of its own: commit (section 4) handles a gesture of one step the same way as a longer one.

