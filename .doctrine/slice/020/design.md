<!-- doctrine:section sec-overview -->
## Overview

### What changes

Today every rule partitions the output: no tile lies outside the screen. This
design adds a scrolling layout for the cell's root (REQ-013, the scrolling
layout requirement). The root lays its children out as equal columns on a
horizontal strip that may be wider than the output, and a camera slides the
strip so the focused column stays on screen.

```
            canvas (as wide as the columns need)
  ┌──────────┬──────────┬──────────┬──────────┐
  │  col A   │  col B   │  col C   │  col D   │ ← new windows append here
  └──────────┴──────────┴──────────┴──────────┘
             ╔═════════════════════╗
             ║      viewport       ║  the padded output area
             ╚═════════════════════╝
             ◄── camera: how far the canvas has slid left
```

Four pieces, each small:

1. **A rule, `run-h`.** Every child gets the same width, the root's `:width`
   param (a fraction of the viewport, default 1/2), and the full height. It is
   `share-h` without the share: weights are ignored.
2. **A camera.** One opaque value per cell, moved by one pure step after
   evaluation. It follows the most recently focused tile and keeps it `:margin`
   pixels (a root param, default 32) inside the viewport. It teleports; there
   is no animation.
3. **Root only.** `run-h` is allowed only at a cell's root, because river has
   no clip request: only the output edge can hide part of a window, so a
   nested strip would draw over its siblings (DEC-217). A new rule trait,
   `root-only-p`, says so, and the three commands that name a rule refuse it
   on any other container.
4. **New windows at the end** of the strip by configuration: the context's
   new-window policy `:last` (DEC-097). No new code.

The camera is applied by translating tiles and container entries inside the
plan. Translation keeps every relative position, so everything that reads
the plan (neighbours, render, chrome, hit-test, drag, float lifting) keeps
reading screen coordinates and does not change.

### Terms

| term | meaning |
|---|---|
| strip | the `run-h` root's columns, laid out left to right from the viewport's left edge |
| canvas coordinates | where evaluation puts a tile, before the camera |
| viewport | the cell's area inset by the style's padding (`padded-area`): what the output shows |
| camera | how far the canvas slides left, in pixels; opaque outside its module |
| origin camera | the camera that moves nothing; every non-strip root has it |
| recent tile | `recent-tile`: the first window of the focus history that the tree holds, so floats are skipped |
| margin | the pixels kept clear between the recent tile and each side of the viewport |
| root-only rule | a rule whose trait `root-only-p` is true; today only `run-h` |

### Where the work sits

Every decision is a pure function in the model layer (ADR-003: pure
decisions below, thin appliers above). The WM layer gains one cell slot and
threads one more plan input. No protocol code changes.

```mermaid
flowchart LR
  subgraph model [model layer: pure]
    camera[camera.lisp<br/>camera value, follow, translate]
    rules[builtin-rules.lisp<br/>run-h, its params, traits]
    plan[plan.lisp<br/>show-camera, plan camera slot]
  end
  subgraph wm [wm layer]
    cell[cell.lisp<br/>cell camera slot, replan]
    wmf[wm.lisp<br/>plan-inputs]
  end
  cmds[commands.lisp<br/>root-only refusal]
  plan --> camera
  plan --> rules
  cell --> plan
  wmf --> cell
  cmds --> rules
```

Only `plan.lisp` and the camera module know a camera's shape changes
anything; the cell stores whatever the plan recorded and hands it back.

### Decisions this design rests on

| record | ruling |
|---|---|
| DEC-217 | scrolling is a rule allowed only at a cell's root, over a camera the cell owns |
| DEC-218 | the camera is an opaque value owned by one module, applied as a pure step after evaluation; the plan records it |
| DEC-219 | the camera follows the recent tile and is not clamped to the strip's ends |
| DEC-220 | the camera lives in the cell, in memory only; restart does not save it |
| DEC-221 | column width and margin are params of the `run-h` root, not style values |
| DEC-222 | root-only is a trait, checked by `set-rule`, `cycle-rule` and `group`; the model stays general |
| DEC-097 | a context's new-window policy overrides `*new-window-policy*` |
| DEC-028 | an edge-move handler answering its own container means the edge exists but cannot move |

Two rulings of the design run have no record of their own: `run-h`'s traits
(§ The `run-h` rule) and the test approach (§ Verification).

### Compatibility

- **A fresh Lisp image.** `rule-traits` gains a slot, and SBCL cannot
  redefine a struct's layout in a running image. `plan` and `cell` gain slots
  too. Start a fresh image once after SL-020 lands.
- **Saved state.** Unchanged. A saved `run-h` root restores as a rule symbol;
  the camera starts at the origin and follows focus on the first plan.
- **SL-019** (rule-owned params, DEC-206) also adds a `rule-traits` slot and
  changes how a rule's params are read. Whichever slice lands second adapts
  one read: the camera step's read of `:margin` from the root's params.

### Boundaries

Not in this design: width presets and per-column widths (REQ-013 criterion
3); animation, wheel and gesture scrolling (IMP-064); centring; scrolling
without moving focus; a vertical strip; contexts side by side on one strip;
IMP-052's on-screen / clipped / off-screen placement classes; a `set-param`
command (IMP-019).

<!-- doctrine:section sec-rule -->
## The `run-h` rule

### Placement

A rule is a pure function `(children params rect active) -> placements`, in
exact rationals, and never sees the style (ADR-004 §6). `run-h` places child
`i` (from 0) at `rect.x + i·w`, where `w` is `:width` of `rect`'s width, with
`rect`'s y and full height. Columns past the right edge of `rect` are placed
there too: the strip simply runs on. Gaps and rings are applied per leaf
after rounding, as for every rule, so the rule adds none.

```lisp
(defun run-width (params)
  "The width of a run's column as a fraction of the viewport, :width in
PARAMS; 1/2 when unset."
  (getf params :width 1/2))

(defun run-margin (params)
  "The pixels the camera keeps clear beside the recent tile of a run, :margin
in PARAMS; 32 when unset. Read by the camera step, not by the rule."
  (getf params :margin 32))

(defun run-h (children params rect active)
  "Place CHILDREN left to right from RECT's left edge, each RUN-WIDTH of RECT's
width wide and RECT's full height; weights are ignored. The strip may run past
RECT's right edge; the camera (SHOW-CAMERA) shows the part around the focus.
Allowed only at a cell's root (root-only-p). New windows join its end when the
context's new-window policy is :last."
  (declare (ignore active))
  (let ((width (* (rect-width rect) (run-width params))))
    (loop for child in children
          for i from 0
          collect (placement (rect (+ (rect-x rect) (* i width)) (rect-y rect)
                                   width (rect-height rect))))))
```

`valid-placements-p` asks only for one sendable placement per child, so
columns outside `rect` pass. A child may be a container and lays out inside
its column as usual; this is neither designed for nor designed out.

Example, a 1000 px wide viewport at x 0, `:width 1/2`, three windows:

| child | canvas rect (x y w h) |
|---|---|
| a | 0 0 500 h |
| b | 500 0 500 h |
| c | 1000 0 500 h |

### Params

Both knobs live on the `run-h` root container (DEC-221). `run-width` and
`run-margin` sit beside each other in `builtin-rules.lisp`, after
`master-ratio`'s pattern. `run-h` reads `:width`; the camera step reads
`:margin` through `run-margin` from the root's `container-params`, the same
accessor the evaluator uses to hand a rule its params. At the REPL:

```lisp
(set-rule 'run-h :root)
;; today's writer is tree-set-param (tree target key value), applied to the
;; cell's tree; a set-param command is IMP-019
(tree-set-param tree :root :width 1/3)
```

No style value is added, so no perturbation row is added (POL-002).

### Traits

```lisp
(rule-traits 'run-h)
(make-rule-traits :axis :horizontal :root-only-p t :move-edge 'run-move-edge)
```

| trait | value | effect |
|---|---|---|
| `axis` | `:horizontal` | the default step, beside and entry handlers work along the strip; directional move swaps columns (DEC-018) |
| `root-only-p` | `t` | new slot, reader `rule-root-only-p`; the commands refuse the rule below the root (§ The root-only refusal); the camera step follows only on such a root (§ The camera) |
| `move-edge` | `run-move-edge` | grow and shrink do nothing |
| `transparent-p` | unset | the root never collapses |

`run-move-edge` answers its own container for every edge: the edge exists and
cannot move (DEC-028). Answering nil would let the climb continue; at the root
there is nothing above, but the handler states the intent, and a column
holding a `share-v` still trades its own vertical edges first.

```lisp
(defun run-move-edge (container child edge delta)
  "The edge-move handler of run-h: CONTAINER itself, since a run's columns all
have one width and no edge of theirs moves (DEC-028)."
  (declare (ignore child edge delta))
  container)
```

### Not in `*rules*`

`run-h` stays out of `*rules*`, the list `cycle-rule` steps through and
whose first entry a new cell's root takes. So `cycle-rule` never lands on
`run-h`, and from `run-h` it moves to the first listed rule (`next-rule`:
"the first when RULE is not listed"). The default-perturbation run reverses
`*rules*`; with `run-h` out of it, the perturbed default root is never a
strip. The way in is explicit: `(set-rule 'run-h :root)` at the REPL or in an
init file. `run-h` is exported beside `share-h`.

### New windows at the end

The context's new-window policy set to `:last` (DEC-097's existing slot,
`context-new-window-policy`) appends a new window as the root's last child:
the end of the strip. An explicit split hint (DEC-025) still wins. This is
configuration, paired with `run-h` in its docstring; no code reads the rule
to choose a position.

<!-- doctrine:section sec-camera -->
## The camera

### Current and target

Today `evaluate-cell` evaluates the tree in the area, then appends the floats
(`show-floating`); `replan` then applies the zoom (`show-zoom`). Every plan
rect is a screen rect, and every tile lies in the padded area.

After this change one pure step, `show-camera`, runs between the two. It
computes the new camera from the previous one and the recent tile, moves the
tiles and container entries by it, and records it in the plan. Floats and the
zoom come after and are not moved, so they stay fixed to the viewport.

```mermaid
sequenceDiagram
  participant A as arrange / fresh-plan
  participant W as plan-inputs
  participant C as cell
  participant P as plan.lisp
  A->>W: inputs for CELL
  W-->>A: area, history, style, camera (the cell's)
  A->>C: evaluate-cell (… camera)
  C->>P: evaluate tree → canvas plan
  C->>P: show-camera plan camera → moved plan, camera recorded
  C->>P: show-floating → floats appended, not moved
  Note over A,C: replan only: show-zoom, then store the plan<br/>and the plan's camera in the cell
```

### The camera module

A new file, `src/model/camera.lisp`, loaded after `geometry`, owns the
camera's shape (DEC-218). Today the camera is one integer, the canvas's
leftward slide in pixels. Nothing outside the file reads it; callers pass it
through and compare cameras with `equalp`. A vertical strip or an animated
camera changes this file only.

```lisp
(defstruct (camera (:constructor camera (x)) (:copier nil) (:predicate nil))
  "Where a strip is seen from: X, the integer pixels the canvas slides left.
Read only through this file's functions; compare cameras with EQUALP."
  (x 0 :read-only t))

(defun origin-camera ()
  "The camera that moves nothing."
  (camera 0))

(defun camera-rect (camera rect)
  "RECT, in canvas coordinates, where CAMERA shows it."
  (rect-moved rect (- (camera-x camera)) 0))

(defun camera-following (camera rect viewport margin)
  "The camera, moving least from CAMERA, that shows RECT, a canvas rect, inside
VIEWPORT with MARGIN pixels clear at its left and right: CAMERA itself when it
already does; RECT's left edge at the margin when RECT is too wide for both.
The bounds are rounded inward, so an integer CAMERA and RECT give an integer
camera."
  (let* ((x (camera-x camera))
         (low (ceiling (+ (rect-x viewport) margin)))
         (high (floor (- (+ (rect-x viewport) (rect-width viewport)) margin)))
         (left (rect-x rect))
         (right (+ left (rect-width rect))))
    (camera (cond ((or (> (- right left) (- high low)) (< (- left x) low))
                   (- left low))
                  ((> (- right x) high) (- right high))
                  (t x)))))
```

In screen terms (`vx`, `vw` the viewport's x and width, `m` the margin):

```
camera' = camera              the tile lies within [vx+m, vx+vw-m]
        = left  - (vx+m)      it lies off the left, or is wider than the room
        = right - (vx+vw-m)   it lies off the right
```

Two properties follow and are tested (§ Verification):

- **In view.** After the step the recent tile lies within the margins, or
  its left edge sits at the left margin when it is wider than the room.
- **Idempotent.** Following the same tile from the answer gives the answer.
  A stored plan, a fresh plan and the next replan therefore agree while
  focus and tree stay put.

A viewport narrower than two margins has negative room, so the tile's left
edge sits at the left margin. The camera is not clamped to the strip's ends
(DEC-219): closing the last columns can leave empty canvas on screen until
focus moves.

### The step

`show-camera` sits in `plan.lisp` beside `show-floating` and `show-zoom`
(ADR-004 §7: pure steps after evaluation).

```lisp
(defun show-camera (plan previous)
  "PLAN, a rule plan in canvas coordinates, with its tiles and container
entries moved by its camera, and the camera recorded. On a root whose rule is
root-only, a strip, the camera follows the recent tile of PLAN's history from
PREVIOUS (CAMERA-FOLLOWING, in the padded area, with the root's RUN-MARGIN),
and is PREVIOUS when the tree holds no window of the history. On any other
root it is the origin camera, and no entry moves."
  …)
```

Its decisions, in order:

| case | camera |
|---|---|
| root rule not root-only | origin camera; entries unchanged |
| root-only, no window of the history in the tree (none focused, or only floats) | `previous`, unchanged |
| root-only, recent tile present (hidden or not) | `camera-following previous` its canvas placement rect |

The recent tile's placement rect is the window's rect after the leaf step
(gaps and rings), so the margin is measured from what the user sees. A hidden
tile (behind a tab) is followed by its rect. The test "is this a strip" reads
the root rule's `root-only-p` trait, not its name: being root-only is what
lets a rule run past the output (DEC-217), so the two travel together and a
future `run-v` needs nothing here.

Moving a window entry is `placement-with` its rect through `camera-rect`;
moving a container entry is `container-entry-with` its rect, reserve (when
present) and content through `camera-rect`. Both helpers are new copy
functions in the `plan-with` style; `hidden-placement` and `hidden-entry`
become one-line callers of them, so each struct's slots are still named for a
copy in one place.

### Who holds the camera

| holder | slot | written by | read by |
|---|---|---|---|
| plan | `camera`, nil in the empty plan | `show-camera`, through `plan-with` | `replan`, `plan-current-p` |
| cell | `camera`, the origin camera when made | `replan` only, after a plan with a camera | `plan-inputs` |

- `plan-with` names the new slot, as its docstring requires.
- `plan-inputs` answers `(values area history style camera)`, the camera
  being the cell's; it stays the one place plan inputs are chosen.
  `evaluate-cell` and `replan` gain a `camera` parameter after `style`, so
  `multiple-value-call` keeps working for `arrange` and `fresh-plan`.
- `replan` stores the plan's camera in the cell when the plan has one. A
  failed evaluation answers the empty plan, whose camera is nil, so the cell
  keeps its camera and the strip does not jump to the origin (DEC-218's
  reason for not reading the camera back from the stored plan).
- `plan-current-p` gains a `camera` argument and compares it with
  `plan-camera` by `equalp`. `drag-live-p` gains a `:camera` key, and its two
  callers (`drag-live-in-p`, `drag-start-site`) bind the fourth value of
  `plan-inputs`. A stored plan's camera equals its cell's by construction;
  the comparison states that the plan's screen positions depend on it.
- The camera is per cell and in memory only (DEC-220): a context switch
  keeps it; restart starts every cell at the origin camera.

### What reads the moved plan

Every consumer below reads screen coordinates from the plan and is unchanged.

| consumer | why nothing changes |
|---|---|
| directional neighbours (`plan-neighbour`) | compares centres of `visible-p` tiles; a translation keeps every comparison, and an off-screen tile is still `visible-p`, so navigation reaches it (REQ-013 criteria 1 and 2) |
| render (`render-operations`) | positions each window at its rect; an off-screen column is shown past the output edge |
| chrome: tab bars, rings, selection outline | read `container-entry-rect`, `container-entry-reserve` and window rects (`chrome.lisp:159-195, 528`), and place each surface with `river-node-v1-set-position` (`wm/chrome.lisp:215-226`); a bar moves with its translated entry, off screen with its column |
| pointer hit-test, drag preview and drop | read plan rects, which are where the user sees the windows |
| float lifting (`lifted-box`) | the translated placement as a fraction of the padded area: a lifted window floats where it was on screen |
| floats (`show-floating`) | appended after the step, scaled onto the padded area: fixed to the viewport |
| zoom (`show-zoom`) | placed in the padded or whole output rect after the step; other entries hidden |
| switcher preview | the seat's history while a switch is pending raises the candidate (`seat-history`, DEC-058), and `plan-inputs` reads it, so the camera follows a previewed window like any focus change; cancelling leaves the camera where it is unless the restored focus is out of view |

### Invariants

- A plan's tiles and container entries are moved by exactly one camera, the
  one it records; floats and zoom are never moved.
- A non-strip root has the origin camera, so every other layout is
  unchanged rect for rect.
- The camera stays an integer slide: placement rects are integers and the
  margin bounds are rounded inward. Plans stay integer (`sendable-rect`).
- Only `replan` writes the cell's camera; a failed evaluation leaves it.

<!-- doctrine:section sec-guard -->
## The root-only refusal

### Where a rule reaches a container

| path | layer | checks root-only |
|---|---|---|
| `set-rule` | command | yes |
| `cycle-rule` | command | yes |
| `group` | command | yes |
| `tree-set-rule`, `tree-group`, the `container` constructor | model | no |

The user-facing paths refuse; the model stays general (DEC-222). Code that
calls the model directly can still build a nested `run-h`; none ships. The
one known unguarded path is ADR-005's output-loss graft, which is unbuilt and
must not nest a strip root when it is built (DEC-220).

### The check

One predicate in `commands.lisp`, shared by the three commands:

```lisp
(defun root-only-refused-p (rule root-p)
  "True, after a warning, when RULE is root-only and the container it is aimed
at is not a cell's root (ROOT-P false)."
  (when (and (rule-root-only-p rule) (not root-p))
    (warn "orrery: ~(~A~) is allowed only at a cell's root; nothing changed."
          rule)
    t))
```

- **`set-rule` and `cycle-rule`** build their container function from one
  helper, `container-with-allowed-rule (container rule)`: `container` itself
  when `root-only-refused-p` refuses (root-p is `container` being `eq` the
  current cell's tree), else `container-with-rule`. An edit that returns the
  same container changes nothing in the tree.
- **`group`** always makes a new container below the root, so it asks
  `(root-only-refused-p rule nil)` before editing and does nothing when
  refused.
- **`cycle-rule`** cannot reach `run-h` while `run-h` is out of `*rules*`;
  the shared check covers a user who lists a root-only rule there.

Cycling from a `run-h` root moves to the first listed rule; the camera step
then sees a non-strip root and answers the origin camera, so the layout
returns to the viewport in one plan.

<!-- doctrine:section sec-impact -->
## Code impact and governance

### Code impact

| path | change |
|---|---|
| `src/model/camera.lisp` (new) | the `camera` struct, `origin-camera`, `camera-rect`, `camera-following` |
| `orrery.asd` | `camera` after `geometry` in the model module; `t/camera.lisp` in the unit tests |
| `src/model/rule.lisp` | `rule-traits` gains `root-only-p` and `rule-root-only-p`; `placement-with`; `hidden-placement` calls it |
| `src/model/builtin-rules.lisp` | `run-width`, `run-margin`, `run-h`; `run-h`'s traits |
| `src/model/resize.lisp` | `run-move-edge` |
| `src/model/plan.lisp` | the plan's `camera` slot, named in `plan-with`; `container-entry-with`, with `hidden-entry` calling it; `show-camera`; `plan-current-p` compares the camera; the header lists the new slot |
| `src/model/drag.lisp` | `drag-live-p` takes `:camera` and passes it on |
| `src/wm/cell.lisp` | the cell's `camera` slot and reader; `evaluate-cell` and `replan` take the camera and run `show-camera`; `replan` writes the cell's camera; the header names `replan` as its only writer |
| `src/wm/wm.lisp` | `plan-inputs` answers the cell's camera as its fourth value |
| `src/wm/drag.lisp` | `drag-live-in-p` and `drag-start-site` bind and pass the camera |
| `src/commands/commands.lisp` | `root-only-refused-p`, `container-with-allowed-rule`; `set-rule`, `cycle-rule` and `group` use them |
| `src/packages.lisp` | exports `run-h`, `rule-root-only-p`, `origin-camera`, `plan-camera`, `show-camera`; the REPL docstring names `run-h`, its params, `:last`, and the fresh-image line |
| `t/camera.lisp` (new), `t/rules.lisp`, `t/plan.lisp`, `t/neighbour.lisp`, `t/commands.lisp`, `t/cell.lisp`, `t/properties.lisp` | the tests of § Verification |
| `t/drag.lisp`, `t/drag-session.lisp`, `t/fixtures/drags.lisp`, `t/plan.lisp`, `t/cell.lisp`, `t/commands.lisp` | callers of `plan-current-p`, `drag-live-p`, `evaluate-cell` and `plan-inputs` pass the camera |

`*rules*`, the style, `scripts/perturb-defaults.lisp` and the restart-state
format do not change.

### Governance applied

| source | how it binds here |
|---|---|
| ADR-003 (pure decisions below, thin appliers above) | the rule, the camera and the step are pure model functions; the cell stores one value |
| ADR-004 §6 (rules never see the style) | width and margin are root params, not style values (DEC-221) |
| ADR-004 §7 (pure steps after evaluation) | `show-camera` sits beside `show-floating` and `show-zoom` |
| ADR-005 (a tree per context and output cell) | the camera is per cell; the unbuilt output-loss graft must not nest a strip (DEC-220) |
| DEC-217 to DEC-222 | as § Overview lists |
| DEC-018 (move follows the rule's axis), DEC-028 (edge answers) | `run-h`'s axis and `run-move-edge` |
| DEC-025, DEC-097 | split hint wins; the context's `:last` policy appends |
| POL-001 (zero warnings), POL-002 (default-perturbation run green) | gates in § Verification; no perturbation row added |
| STD-001 (tests supply the config they read) | tests pass `:width` and `:margin` explicitly, and set `:last` where they rely on it |
| STD-002, STD-003 | tests state behaviour; `gen-tree-literal`'s `:root-rule` is the one new shared helper |

### For reconcile (not decided here)

- ADR-004 §2's `run` row (root only, one fixed width, a camera) and §6
  (evaluation gains the camera step).
- CPT-003 (rules) and SPEC-002's rule table: name `run-h` and the
  `root-only-p` trait.
- DEC-018's "Offscreen" wording: a scrolling reading.
- DEC-192's pointer "left to scrolling (REQ-013)" now points past SL-020.
- REQ-013: criteria 1 and 2 covered; criterion 3 stays open.

### Assumptions and open points

- **river places a window past the output edge without complaint.** SL-016's
  float overhang relies on it; the hand check in § Verification confirms it
  for whole columns.
- **A single output (ASM-004).** Plan rects are global compositor
  coordinates and orrery lays out one output, so a column moved off screen
  is drawn nowhere. With a second output beside it, off-strip windows would
  be drawn on that output and take pointer input there. This holds while the
  user runs one display; IMP-102 carries the follow-up.
- **SL-019 ordering.** Whichever of SL-019 and SL-020 lands second adapts the
  camera step's `:margin` read and merges the two `rule-traits` slots.
- No open question blocks this design.

<!-- doctrine:section sec-verification -->
## Verification

Pure examples per module, one property, no new end-to-end test. Each test
passes the params and policy it relies on (STD-001) and states behaviour
(STD-002).

### Fixtures

- `gen-tree-literal` (`t/properties.lisp`) gains `:root-rule`: the root's
  rule, random as today when absent. `random-params` gains a `run-h` case
  that sometimes gives `:width` and `:margin`.
- `run-h` does **not** join `*built-in-rules*` (`t/fixtures/rules.lisp`).
  That list fans generic tests out over rules at any depth, and its
  properties assert that no two tiles share a pixel, which a nested strip
  breaks by design.

### Tests by module

| module | test (behaviour) |
|---|---|
| rule | `run-h` gives every child the same width, `:width` of the rect, and the full height, left to right from the rect's left edge |
| rule | `run-h` ignores weights; columns past the rect's right edge are placed, not dropped |
| rule | `run-h` with no `:width` uses half the rect |
| resize | growing or shrinking a column of a `run-h` root changes nothing |
| resize | a `share-v` inside a column still trades its own vertical edges |
| camera | a rect already within the margins leaves the camera where it is |
| camera | a rect off the left moves the camera so its left edge sits at the left margin |
| camera | a rect off the right moves the camera so its right edge sits at the right margin |
| camera | a rect wider than the room has its left edge at the left margin |
| camera | the origin camera moves no rect |
| plan | on a `run-h` root, tiles and container entries (rect, reserve, content) move by the recorded camera; floats do not |
| plan | on any other root the camera is the origin and the plan equals the unshown plan |
| plan | with no window of the history in the tree, the previous camera is kept |
| plan | `plan-current-p` is false for a plan recorded with another camera |
| neighbour | from the focused column, the neighbour to the right is reached when it lies off screen |
| cell | `replan` stores the plan's camera; after a failed evaluation the cell keeps its camera |
| commands | `set-rule 'run-h` on a non-root container warns and changes nothing; on the root it sets the rule |
| commands | `group` with `run-h` warns and changes nothing |
| commands | `cycle-rule` from a `run-h` root moves to the first rule of `*rules*` (bound by the test) |
| commands | with the context's policy `:last`, a new window becomes the root's last column |

### The property

Over `run-h`-rooted trees from `gen-tree-literal :root-rule 'run-h`, random
areas, histories and previous cameras: after `show-camera`, the recent
tile's rect lies within the viewport's margins, or its left edge sits at the
left margin when it is wider than the room; and showing the same canvas plan
from the answer's camera gives the same camera (idempotence).

### Gates

- Unit and integration suites green; zero warnings (POL-001).
- The default-perturbation run green (POL-002). It gains no row: `*rules*`
  and the style are unchanged.
- **By hand on river** (VH, verified by the user): set a root `run-h` with
  more columns than fit; walk focus off both edges; the strip follows and
  windows past the output edge are placed without complaint.

