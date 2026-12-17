<!-- doctrine:section sec-1 -->
## What changes, and where the boundary sits

A scrolling strip is a cell whose root container uses the `run-h` rule. Today, when focus moves to a column that is out of view, the strip jumps to its new place in one step. With this change it slides there over 180 ms. Moving focus again during the slide starts a new slide from where the strip is drawn at that moment. When a slide ends, the strip rests exactly where it would have jumped to, and nothing wakes the compositor any more.

The layout does not learn about time. A cell still stores one plan, the *target plan*, evaluated at the target camera (ADR-004, DEC-218). The new state is a whole number of pixels, the strip's *offset*: how far right of its target the strip is drawn. An offset eases to 0. What is drawn is the *frame plan*: the target plan with its tiles, containers and their bars shifted by the offset, and its floats left alone (DEC-329).

The diagram shows which part owns what, and which way data flows.

```mermaid
flowchart LR
  subgraph wmthread["WM thread"]
    arrange["arrange: evaluate the layout"] --> target["target plan, stored in the cell"]
    target --> render["render: read the clock once, work out each strip's offset"]
    render --> record["drawn strips: what the last render drew"]
    record --> render
    target --> frame["frame plan: target plan shifted by the offset"]
    record --> frame
    frame --> screen["window positions and chrome"]
    frame --> pointer["hit-testing"]
  end
  render -- "full while a strip moves" --> handoff["motion handoff"]
  handoff --> ticker["ticker thread"]
  ticker -- "manage_dirty, every 1/60 s" --> river["river"]
  river -- "manage, then render" --> arrange
```

The loop through river is the only thing that repeats. Each tick runs the ordinary manage and render path, which costs about 0.3 ms with 8 windows (CHR-043). There is no second drawing path.

| Layer (ADR-003) | What it gains |
|---|---|
| L1 model | `animation.lisp`: the motion, the drawn strip and the step between two renders. `plan.lisp`: the frame plan. `builtin-rules.lisp`: two parameter readers. All pure. |
| L2 wm | The motion clock, the record of drawn strips, the step in `render`, the rules for tile drags, and the handoff. |
| L4 session | The ticker thread. |

Out of scope: animating anything but the camera, window sizes, a motion policy in the style (IMP-170), a cadence that follows the display's refresh rate (IMP-169), and the accidental swap of ISS-046.

<!-- doctrine:section sec-2 -->
## The motion layer

`src/model/animation.lisp` is new and pure. It is loaded after `plan`, whose readers it uses. It is given the time as an *instant*, a real number of milliseconds on a monotonic clock. It never reads a clock and never counts ticks, so a late or merged tick changes how often the strip is drawn and not where it is.

```lisp
(defstruct motion
  "An offset easing to 0: FROM pixels at the instant START, over DURATION
milliseconds, along EASING."
  from start duration easing)

(defun motion-offset (motion instant)
  "The whole pixels MOTION is from rest at INSTANT: 0 once its duration is over."
  (let ((elapsed (- instant (motion-start motion)))
        (duration (motion-duration motion)))
    (if (>= elapsed duration)
        0
        (values (round (* (motion-from motion)
                          (easing-remaining (motion-easing motion)
                                            (/ elapsed duration))))))))
```

`easing-remaining` is the share of the distance still to go at a progress from 0 to 1: `1 - p` for `:linear` and `(1 - p)^3` for `:cubic-out`. Both only ever fall, so once an offset rounds to 0 it stays 0. That gives one test for a live motion: its offset is not 0. At the defaults a 480 pixel scroll is drawn at offsets 480, 202, 60, 8 and 0 after 0, 45, 90, 135 and 170 ms. It ends a little before the 180 ms are over, when less than half a pixel is left. An easing that overshoots would cross 0 in mid-motion and would need a different test, so none is offered.

### The drawn strip

Render keeps one value for each strip it draws:

```lisp
(defstruct drawn-strip
  "A strip as a render drew it: the target PLAN of its tiles as displayed, the
MOTION still live after that render or nil, and the OFFSET it was drawn at, 0
exactly when MOTION is nil."
  plan motion (offset 0))
```

One pure function makes the next one:

`strip-after (strip plan instant)` answers the drawn strip that follows `strip` when `plan` is the target at `instant`. `strip` is nil when there is nothing to ease from. The second value is true when the strip should have eased and its settings are invalid.

| Situation | Answer |
|---|---|
| `strip` is nil, or the two plans have no held window | At rest. Any motion is dropped. |
| The camera of `plan` equals the camera of the plan last drawn | The same motion, advanced to `instant`; at rest when there is none or it has ended. |
| The camera changed, and the starting offset is 0 | At rest. Any motion is dropped. |
| The camera changed, and the settings are invalid | At rest, with the second value true. |
| The camera changed, and `:duration` is 0 | At rest. |
| The camera changed otherwise | A new motion from the starting offset, starting at `instant`. |

The second row covers a layout edit during a slide that leaves the target camera alone: the slide goes on over the edited layout. It needs a held window (below) all the same, so a strip whose tiles are all replaced at once does not take over the slide of the tiles before them. The last row covers a retarget as well as a first scroll. It needs no case of its own, because the starting offset already includes the offset last drawn.

### The starting offset

The *held window* is the first window in the focus history of the new plan that both plans show as a tile (DEC-337). Shown means that its placement is visible: an inactive tab has a place in the plan, but is never drawn there. A column scrolled out of view counts as shown. Both are plans of the tiles as displayed. A window that also floats in the pinned context or in a shown pad is drawn there and not in the strip, so it is no tile of the strip's plan, and the place the layout gives it is never used. The starting offset is its x in the plan last drawn, plus the offset last drawn, less its x in the new plan. Plans hold whole-pixel tiles, so the offset is a whole number.

Holding a window, and not the camera, matters when an edit moves the columns and the camera together. Take half-width columns a, b, e and f in a 960 pixel viewport, with f focused. Closing a moves the camera from 960 to 480, but f stays where it is on screen. Its starting offset is 0, so nothing moves.

Holding a window has a cost when the held window itself moves far along the strip. In the same strip with a focused, `demote` moves a to the end and the camera goes from 0 to 960. The first frame draws a where it was, at x 27, with the other columns already in their new order to its left and nothing to its right. The empty half of the viewport fills as the strip slides 480 pixels right. `promote` can do the same at the other end, as can `swap-next` and `swap-previous` when they wrap round, and closing the last column leaves the same gap where it was. This is accepted: the gap is gone when the slide ends, and the window being watched does not jump. The starting offset is not limited to the ends of the strip.

### Which plans are strips

`easing-strip-p (plan)` is true when the plan has a tree, the root's rule is root-only (the test `show-camera` uses for a strip), and no tile in it is zoomed (DEC-340). The empty plan of a failed evaluation has no tree, so it is no strip. A fullscreen window in any part of the display hides the tiles too, and a plan of the tiles alone cannot show that, so render checks it (sec-4). A maximised float, in this context or above it, leaves the slide alone.

<!-- doctrine:section sec-3 -->
## The frame plan

`frame-plan (plan offset)`, in `src/model/plan.lisp`, answers `plan` drawn `offset` pixels right of rest. At offset 0 it answers `plan` itself.

The shift already exists. `moved-plan` moves a plan's tiles, container entries and bars by a camera, and `show-camera` is its only caller. Two changes let it serve both:

1. **It moves the tiled layer only.** A window entry moves when `plan-layer` says its window is tiled, and a bar when its subject is. Containers are always tiled. `show-camera` runs before floats are added, so its result is the same as today. The stored plan does hold floats, and they and their title bars now stay put.
2. **It composes cameras.** The camera recorded is the plan's own followed by the one applied, through a new function in `camera.lisp`, `camera-then`. A rule plan has no camera, which counts as the origin, so `show-camera` records what it records today. A frame plan records the camera its tiles are seen from (DEC-329).

An offset becomes a camera through a second new function in `camera.lisp`, so the sign convention stays inside the module that owns cameras (DEC-218):

```lisp
(defun frame-plan (plan offset)
  (if (zerop offset) plan (moved-plan plan (offset-camera offset))))
```

`frame-plan` needs no exception for a zoomed tile, because a plan with one is never a strip and so has offset 0.

### One reader of the display

`cell-tiers` (`src/wm/context.lisp`) builds each tier from its cell's stored plan. It will build it from the cell's frame plan:

```lisp
(defun cell-frame-plan (wm cell)
  "CELL's target plan shifted by the offset its strip was last drawn at."
  (frame-plan (cell-plan cell) (cell-offset wm cell)))
```

`cell-offset` is the offset in the cell's drawn strip, or 0 without one. Every reader of `wm-tiers` then gets frame plans:

| Reader | What it takes from a tier's plan | Effect of the shift |
|---|---|---|
| `render` | positions | wanted: this is what is drawn |
| `drag-start-site` | hit rects | wanted: what is drawn is what is hit (DEC-332) |
| `drag-finish` | hit rects of the tiers above the tiles | none: those tiers hold floats |
| `arrange` | sizes and zooms | none: a shift changes neither |
| `settle-drags`, `focus-other-layer`, `toggle-pinned-focus` | zooms, window lists, the active leaf | none |

One caller needs the display at rest: the step in render that works out the offsets (sec-4). It reads `target-tiers`, the same composition over the stored plans. `cell-tiers` and `display-tiers` take a `plans` flag today, which is nil for a reader that wants windows only. The flag becomes the function that reads a cell's plan: `cell-frame-plan` by default, the stored plan for `target-tiers`, and still nil for windows only.

Everything that asks about the layout reads `cell-plan`, `cell-camera` or `fresh-plan`, and stays on the target: `plan-current-p`, the drag comparisons, directional focus, the box of a tile that is floated, and the `tree` query. Nothing stores a frame plan, so a closed window leaves it when it leaves the target plan. That is after the presses of the same manage sequence are handled, so the pointer must not read a closed window from the tiers (DEC-332). `open-plan` answers a plan less its closed windows, by `plan-without`, and `pointer-tiers` answers `wm-tiers` with each plan so reduced. `drag-start-site` reads `pointer-tiers`. The drop in `drag-finish` reads it for the tiers above the tiles, and gives `drag-target` the `open-plan` of the cell's stored plan. The checks that a drag is still live keep the whole plans, so a press focuses the live window beneath a closed float, and a drop lands on the live one where a closed window was in the way. A tile drag that such a press starts ends in the same sequence, as a tile drag does today whenever a float leaves the layout. Today's code lacks the filter.

Between `arrange` and the render that follows it, the offset belongs to the plan drawn before. Nothing reads positions from the tiers in that gap: presses are handled before `arrange`, and the drag check after it reads zooms only.

<!-- doctrine:section sec-4 -->
## Render moves the strip

Render alone starts, advances and ends motions (DEC-338). Before it reads the tiers, it replaces the record of drawn strips:

```lisp
(defun advance-strips (wm)
  (let ((instant (motion-instant))
        (tiers (target-tiers wm)))
    (flet ((advanced (tier)
             (let ((cell (tier-cell tier))
                   (plan (tier-plan tier)))
               (multiple-value-bind (strip invalid-p)
                   (strip-after (unless (wm-tile-drag-since-render-p wm)
                                  (cell-drawn-strip wm cell))
                                plan instant)
                 (when invalid-p (warn-of-motion-settings plan))
                 (cons cell strip)))))
      (setf (wm-drawn-strips wm)
            (when (easing-possible-p wm tiers)
              (loop for tier in tiers
                    when (and (eq :tiled (tier-layer tier))
                              (easing-strip-p (tier-plan tier)))
                      collect (advanced tier)))
            (wm-tile-drag-since-render-p wm) (tile-drag-running-p wm))))
  (signal-motion wm))
```

`easing-possible-p` is false in two cases: some tier shows a fullscreen window (`plan-fullscreen-p`), or the motion handoff is closed, which means there is no ticker to finish a slide (sec-6). `wm-tile-drag-since-render-p` is described under Drags.

`wm-drawn-strips` is a new slot of the WM: an association list from cell to drawn strip. It is written only here. It sits beside `wm-rendered-layers`, the other record of what the last render did. Keeping it out of the cell keeps the cell free of time. Because it is replaced whole, it holds exactly the strips the last render drew, or none when easing was not possible. A strip with no entry is drawn at rest, so DEC-340 needs no further code:

| Event | Why the strip is drawn at rest |
|---|---|
| Switching to another context, or back | The cell was not drawn by the last render, so it has no entry. |
| The first render after a start or a restart | The list is empty. Nothing about motion is saved. |
| The root's rule changes to or from `run-h` | One of the two plans is no strip, so one of the two renders leaves no entry. |
| A tile is maximised or made fullscreen, or stops being so | The same. |
| A fullscreen window covers the strip, from this context, the pinned one or a pad, or stops covering it | Renders under it leave no entries. |
| A context is removed during a slide | Its entry goes with the next render. |
| A tile drag has run since the last render | Render passes no earlier strip. |
| The ticker has ended | The handoff is closed, so renders leave no entries. |

The states of one strip, as render sees them:

```mermaid
stateDiagram-v2
  state "No entry" as none
  state "At rest" as rest
  state "Moving" as moving
  [*] --> none
  none --> rest: drawn as a strip
  rest --> moving: camera changed, offset not 0
  moving --> moving: tick, or camera changed again
  moving --> rest: offset reaches 0
  moving --> rest: invalid settings, no held window or a tile drag
  rest --> none: hidden, zoomed, another rule or no ticker
  moving --> none: hidden, zoomed, another rule or no ticker
```

**Drags.** When a tile drag has run at any time since the last render, render ignores what it drew before, so every strip is drawn at rest (DEC-334, DEC-339). That covers a scroll caused by the press, by a step, or by the release: the exchange a swap drop makes, or a last resize step that arrives with the release. The strip is still recorded, at rest, so the next scroll eases.

The WM keeps that fact in a new slot, `tile-drag-since-render-p`. `grab-site` sets it when it starts a `:swap` or `:resize` drag. Render reads it, and then sets it to whether such a drag is still running (`tile-drag-running-p`). Render cannot work it out from the seats alone, because it may never see the drag:

- A press and its release can arrive in one manage sequence. A window that opens or closes in that sequence, or a lock, can end the drag too.
- A seat that river removes takes its drag with it.
- A slot that holds `:ending` does not say what kind of drag ended, and the end of a float drag must not stop a slide.

The slot records a fact about drags. What follows from it is decided in render alone, and no drag code calls motion.

**The first frame.** The first render of a slide draws the held window where it already was, so movement is seen about a frame later. It costs one extra render and avoids losing the start of a slide: river may hold the render back for up to 100 ms while clients resize.

**The clock.** `motion-instant`, beside `clock-instant` in `src/wm/wm.lisp`, answers milliseconds as an exact rational from `sb-unix:clock-gettime` on `sb-unix:clock-monotonic`. Render reads it once a pass. Tests rebind it. `clock-instant` stays the wall clock for event timestamps.

**What each frame sends.** A shift changes only origins, so chrome surfaces are moved and not redrawn. Each tier's chrome is worked out from that tier's plan alone, so a float above the strip does not change the shape of a ring that passes under it. An unchanged state publishes nothing to subscribers, so ticks add no events to the stream.

<!-- doctrine:section sec-5 -->
## The pointer during a slide

A press hits what is drawn, because `drag-start-site` reads frame plans. A tile drag cannot start while its strip moves (DEC-339). The press still focuses the tile under the pointer, which may start the next slide.

The refusal belongs in `site-drag`, the pure function that decides what a request makes of a site. `drag-start-site` must not refuse, since `grab-site` also uses its answer to focus. `site-drag` gains an argument, `moving-p`, and answers nil for a tile when it is true. `grab-site` then does what it already does for a press with nothing to drag: it focuses and starts nothing. `grab-site` passes whether `cell-offset` of the hit cell is not 0.

| Press during a slide | Result |
|---|---|
| Swap or resize on a tile | Focuses the tile as drawn. No drag. |
| Move or resize on a float, or a press on its title | The drag starts and runs. The strip goes on sliding beneath it. |
| A tab or title in the strip | Focuses, as today. River names the surface that was pressed, and the surface is where it is drawn. |

A press on a partly visible tile of a strip at rest is unchanged. It focuses, the drag starts, and the scroll that follows is drawn at once, also when the release arrives in the same sequence (sec-4). The drag's own plan is a fresh target plan, and the strip stays at rest until after the drag ends, so a running tile drag never meets an offset.

A closed window takes no press, even before its place in the plan is gone (sec-3).

`settle-drags` already names the two kinds of tile drag in a literal list. `tile-drag-p`, in `src/model/drag.lisp`, replaces it. `grab-site` and `tile-drag-running-p` use it too.

<!-- doctrine:section sec-6 -->
## The ticker

Something must wake the WM for each frame. The WM holds a handoff, `wm-motion-handoff`: the locked slot that already passes snapshots to the restart-state saver. `signal-motion`, the last step of `advance-strips`, keeps it full while a drawn strip has an offset and empty otherwise. It writes only when that changes, because every write wakes the threads that wait, and a render at rest must not wake the ticker (DEC-341). The WM compares with the value in the slot, which it may read without the lock: the WM thread is the only one that writes it, and the ticker never takes it. A WM without a ticker, as in unit tests, fills a slot nobody reads.

`src/session/ticker.lisp` holds the thread's loop:

```lisp
(defun run-ticker (wm)
  (loop with handoff = (wm-motion-handoff wm)
        with due = 0
        while (and (eq :full (handoff-wait handoff))
                   (send-manage-request wm))
        do (setf due (next-tick due (motion-instant)))
        until (handoff-wait-closed handoff (/ (- due (motion-instant)) 1000))))
```

`handoff-wait` leaves the value in the slot, so it does two jobs. While the slot is empty it is the sleep between slides, with no timeout. While the slot is full it answers at once, and is the check before each request. `handoff-wait-closed` sleeps until the next tick and ends early only for a close.

`next-tick (due now)` is pure and lives in `animation.lisp`. It answers one period, 1/60 s, after `due`. When that has already passed, after a pause between slides or a late wake, it answers one period after `now`. Deadlines are absolute, so the error of one sleep does not add to the next.

```mermaid
sequenceDiagram
  participant R as render (WM thread)
  participant H as handoff
  participant T as ticker
  participant V as river
  Note over T: asleep on an empty slot
  R->>H: put t (the camera changed)
  H-->>T: full
  loop every 1/60 s while full
    T->>V: manage_dirty, through the gate
    V->>R: manage, then render: the slot stays full
  end
  V->>R: the last render: offset 0
  R->>H: empty
  Note over T: asleep again
```

- **Requests do not pile up.** River merges `manage_dirty` requests into one sequence, so a slow WM gets fewer frames and the same motion.
- **The first request comes at once.** It goes out as soon as the slot fills and draws the strip almost where it was. That costs one manage and render per slide, and keeps the loop to a single check.
- **At most one late request.** The slot can empty just after the ticker's check. That request still goes out, and another may already be waiting in river. So up to two manage sequences can follow the render that puts the strip at rest. They change nothing, and no more follow.
- **No closure is posted** (DEC-341). Render works everything out from the clock.

### Lifecycle

`start` starts the ticker before the WM thread, so that a ticker that cannot be created is known before anything is drawn. The ticker sleeps until the first slide. The teardown closes the handoff beside `close-gate`, so the ticker ends however the WM thread ends: a stop, river closing the connection, or an error. A request already under way holds the gate, and `close-gate` waits for it, so nothing is sent on a freed display. Neither `stop` nor `main` needs to know about the ticker.

**Failure.** Animation is optional, so its failure must not harm the session. One rule covers every case: a closed handoff means nothing eases (sec-4). Other threads close it, so render asks with `(handoff-wait-closed handoff 0)`, which takes the lock and answers at once.

- A condition in the loop is reported and ends the thread, through the existing `call-guarded`. However the loop ends, the thread closes the handoff and then asks for one last manage sequence, so a strip stopped in mid-slide goes to rest. That request is guarded too: if it fails, the strip goes to rest at the next render that comes. After a normal teardown the gate is closed and nothing is sent.
- If the thread cannot be created, `start-ticker` reports it and closes the handoff, and `start` goes on. No strip has been drawn yet, so none can be stopped in mid-slide.
- If the WM thread cannot be created, the ticker must not outlive the attempt. The teardown in `run` moves to a function, `tear-down`, which `run` calls as it ends and `start` calls before it lets the error through. It closes the gate and the handoff, releases the connection and clears `*wm*`, so `start` can be tried again.

From then on scrolls jump, as they do today, and tile drags start as usual.

The saver and the event subscribers each start a thread that reports to the `*error-output*` of whoever started it. The ticker would be a third copy of that, so a small helper in `session.lisp`, `make-reporting-thread (name function)`, takes over the shared part in all three.

The handoff is state shared between threads, and ADR-002 lists all such state. Reconcile adds it there by a revision (DEC-341).

<!-- doctrine:section sec-7 -->
## Settings

Both settings are parameters of the `run-h` root, beside `:width` and `:margin` (DEC-221, DEC-330, DEC-342).

| Parameter | Values | Default |
|---|---|---|
| `:duration` | a real number of milliseconds, 0 or more; 0 turns the slide off | 180 |
| `:easing` | `:cubic-out` or `:linear` | `:cubic-out` |

`run-duration` and `run-easing`, in `builtin-rules.lisp`, read them as `run-margin` reads its own. `tree-set-param` changes them at the REPL. They are read when a slide starts, so a change applies from the next scroll.

Any other value of either means the strip moves at once, and orrery warns once for that scroll. The warning names the parameter and the value. It cannot repeat for the same scroll, because the next render sees an unchanged camera. A bad value is not reported when it is set, since `tree-set-param` accepts any value for any rule, nor when a camera change leaves the held window in place, since nothing would have moved.

Both values are numbers or keywords, which the restart state already saves. Neither is a shipped variable, so the default-perturbation run (POL-002) gains no row.

<!-- doctrine:section sec-8 -->
## Code impact and verification

| Path | Change |
|---|---|
| `src/model/animation.lisp` (new) | `motion`, `motion-offset`, `easing-remaining`, `drawn-strip`, `strip-after`, `easing-strip-p`, `next-tick` |
| `src/model/camera.lisp` | `camera-then`, `offset-camera` |
| `src/model/plan.lisp` | `moved-plan` moves the tiled layer and composes cameras; `frame-plan` |
| `src/model/builtin-rules.lisp` | `run-duration`, `run-easing`, and the check on their values |
| `src/model/drag.lisp` | `tile-drag-p` |
| `src/model/display.lisp` | `tier-with-plan`, which `compose-display` uses too |
| `src/wm/wm.lisp` | `motion-instant`; slots `drawn-strips`, `tile-drag-since-render-p` and `motion-handoff`; `advance-strips`, called by `render`; `easing-possible-p`; `signal-motion` |
| `src/wm/context.lisp` | `cell-offset`, `cell-frame-plan`; `cell-tiers` and `display-tiers` take the function that reads a cell's plan; `target-tiers` |
| `src/wm/drag.lisp` | `site-drag` takes `moving-p`; `open-plan` and `pointer-tiers`, read by `drag-start-site` and `drag-finish`; `grab-site` records that a tile drag started; `tile-drag-running-p`; `settle-drags` uses `tile-drag-p` |
| `src/session/ticker.lisp` (new) | `run-ticker`, `start-ticker`. Loaded after `session.lisp`, whose `send-manage-request` it calls; `session.lisp` declares `start-ticker` ahead, as `wm.lisp` does for functions of later files |
| `src/session/session.lisp` | `start` starts the ticker; `tear-down`, the teardown of `run`, closes the handoff too; `make-reporting-thread` |
| `src/session/saver.lisp`, `src/session/subscribers.lisp` | use `make-reporting-thread` |
| `src/packages.lisp`, `orrery.asd` | exports and files |
| `t/fixtures/waiting.lisp` | `with-clock` takes the name of the clock |
| `t/fixtures/drags.lisp`, `t/fixtures/plans.lisp`, `t/fixtures/wm.lisp` | helpers for drags, slide settings (`slide-params`) and closing items |
| `t/arrangement.lisp` | the one test on a real river |
| `t/restore.lisp` | `closing-item` moves to the fixtures; the test of `motion-instant` |
| `docs/architecture.md` | the file map, and the ticker among the threads |

`src/wm/cell.lisp` does not change, contrary to the slice's first estimate: motion state belongs to the record of what was drawn.

### Invariants

1. The stored plan and the cell's camera are the same with and without animation.
2. After a slide, the frame plan is the target plan itself.
3. The handoff is full exactly when the last render drew a strip at an offset other than 0.
4. A tile drag runs only over a strip at rest.
5. No pure function reads a clock.
6. With the handoff closed, every strip is drawn at rest.

### Tests

Every motion test states `:duration` and `:easing` itself (STD-001). `with-clock`, the fixture that rebinds `clock-instant`, will take the name of the clock to rebind, so that it serves `motion-instant` too (STD-003).

**Pure** (`t/animation.lisp`, `t/plan.lisp`, `t/camera.lisp`, `t/drag.lisp`)

- A linear motion is at its start, half way and 0 at 0, half and all of its duration; a cubic-out one has an eighth left at half time.
- An instant long after the end gives 0.
- A focus scroll's first frame draws every column where the render before drew it.
- A retarget in mid-slide draws the held window where it was last drawn.
- Opening a window that scrolls the strip eases from the window that had the focus.
- Closing an off-screen column to the left starts no slide.
- Moving the focused column to the far end of the strip draws it first where it was, with space past the strip's end, and ends with none.
- An inactive tab is not the held window, though both plans hold it.
- When the focus and the column order change together, the held window comes from the new plan's history.
- With no window in common, an unchanged camera or a `:duration` of 0, no slide starts. An edit that leaves the camera alone does not stop a slide, unless it replaces every tile.
- The frame plan at offset 0 is the target plan. At another it moves tiles, containers and their bars, and leaves a float and its title. The camera it records is the one its tiles are seen from, also when the target camera is not the origin.
- A plan with a maximised or a fullscreen tile is no easing strip.
- `site-drag` refuses a tile while its strip moves, for a swap and for a resize, and not a float.
- `next-tick` keeps its cadence, and starts again after a pause or a late wake.

**On a hand-built WM, with the clock rebound** (`t/motion.lisp`)

- A focus scroll sends changing positions over several renders and ends on the target's. The handoff is full during it and empty after.
- The stored plan, the camera and the `tree` query answer the same during a slide, with the offset checked not to be 0, as after it.
- Consecutive renders with no manage between them advance the slide.
- The bar and the ring of a tile are sent where the tile is drawn, with the offset checked not to be 0, and are not redrawn. A press on a bar with several tabs, during a slide, focuses the tab drawn under the pointer, at a point where the bar at rest has another. So does a press at a point where the bar of the frame before has another.
- Renders at rest wake nothing that waits on the handoff.
- A context switch, a rule change and a tile zoom each draw the strip at rest, from rest and in mid-slide.
- A fullscreen float in this context, in the pinned one and in a pad each draws the strip at rest, in mid-slide and on the manage that uncovers it. A maximised float does not.
- A window that is a tile and was drawn as a pinned float, focused in the sequence that hides the pins, is not the held window. The slide starts from a tile that was drawn. The columns are also reordered in that sequence, so that the two would start it from different places.
- Each invalid setting draws at rest and warns once over several renders.
- During a slide, a swap or a resize press on a tile focuses the tile as drawn and starts no drag; a press on a float starts one, and the strip goes on sliding.
- A resize drag that scrolls the strip draws it at rest, also when its last step and the release arrive in one sequence. So does a swap drop that scrolls. The next focus scroll eases.
- A press that scrolls and starts a swap draws the strip at rest when its release arrives in the same sequence, and when a window opened or closed in that sequence, or a lock, ends the swap. So does the first render after river removes the seat of a running swap, when the other seat's focus scrolls the strip. A float drag that ends in mid-slide does not stop the slide. The focus scroll in the first sequence after a drop eases.
- A press on a tile that closed since the last render focuses nothing and starts no drag, at rest and during a slide. A press on a float that closed, over a live tile, focuses the tile. A swap dropped there lands on the tile. A swap dropped where the hit rects of a closed tile and a live one overlap lands on the live one.
- With the handoff closed, a focus scroll is drawn at rest and a tile drag starts.

**Ticker** (`t/ticker.lisp`, real time, no compositor)

- It requests manages while the handoff is full. Once the handoff is empty it goes back to waiting on it: the test sees the thread about to wait, and then that no request follows its last check.
- It waits between requests: the first goes out at once, and N more take at least N periods, measured from before the slot filled. There is no check that they come soon enough, only a limit against a hang (STD-004).
- It ends when the handoff is closed, both asleep and between ticks, and when the gate is closed. The test waits for the thread to end, then checks that nothing was sent after the gate closed.
- A condition in the loop is reported, closes the handoff and asks for one more manage. When that request fails too, nothing escapes the thread. A thread that cannot be created is reported and closes the handoff before the WM thread starts, and the session starts.
- When the WM thread cannot be created, `start` signals, the ticker ends, and a second `start` is not refused.

**Headless, one test** (`t/arrangement.lisp`): on a real river, a focus scroll draws at least one position between start and target, and settles on the target. Only river can show this (STD-005): that a manage request from another thread, while nothing else happens, brings a manage and a render, and so the next frame. The test waits for the target position. That nothing is sent afterwards needs no river: the handoff is empty at rest, and a ticker with an empty handoff waits.

`in-wm-settled` waits until river is idle, and river is idle between two ticks of a slide. So it can return in mid-slide, and a test that needs the strip at rest waits for an empty handoff instead.

**Restart**: the existing round-trip of a strip's parameters also carries `:duration` and `:easing`.

No existing test needs `:duration 0`. On 2026-12-16 a prototype of this design, with the slide on by default and the ticker running, passed both suites as they stood, and again over main after SL-035's fifth phase and the new waiting helpers (c7ef5cfc). On a headless river it ticked every 16 to 17 ms, came to rest after about 168 ms and then sent nothing.

### Order of work

SL-035 is in progress and changes `context.lisp`, `packages.lisp` and `orrery.asd`; this slice should start after it lands. It touches `cell-tiers` in one line and does not depend on which tiers are shown. SL-036 changes what a strip lays out. Neither slice needs the other. This slice shifts whatever the strip lays out, and a window that leaves or enters the displayed tiles is a tile of only one of the two plans, so it is never the held window.

### Governance at reconcile

ADR-002 gains the motion handoff by a revision. ADR-004 says that river requests and chrome geometry come from the stored plan; a revision makes that the frame plan, which is worked out from the stored plan (DEC-329). SPEC-001 gains the ticker and render's step, SPEC-002 and SPEC-003 the distinction between target plan and frame plan, and SPEC-006 the pointer rules. REQ-027 gains the motion handoff, and REQ-068 a criterion for a press on a tile of a sliding strip. PRD-001 gains the same pointer rule, and PRD-002 the new terms. DEC-041, DEC-094, DEC-128 and DEC-270 each get a note that what is drawn and hit is the frame plan. No accepted decision is reopened.

