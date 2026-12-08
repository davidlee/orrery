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
   evaluation. It follows the most recently focused tile: when that tile is
   not wholly on screen, the camera moves so it lands `:margin` pixels (a
   root param, default 32) inside the edge it crossed. Columns that fit never
   scroll. It teleports; there is no animation.
3. **Root only.** `run-h` is allowed only at a cell's root, because river has
   no clip request: only the output edge can hide part of a window, so a
   nested strip would draw over its siblings (DEC-217). A new rule trait,
   `root-only-p`, says so: `set-rule` and `group` refuse it on any other
   container, and `cycle-rule` never offers it there.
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
| margin | how far inside the viewport's edge the camera lands a tile it had to move, capped so a tile that fits stays wholly in view |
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

Only the camera module reads a camera's contents. `plan.lisp` computes and
applies a camera through that module's functions; the cell stores the camera
the plan recorded and hands it back as the next plan's input.

### Decisions this design rests on

| record | ruling |
|---|---|
| DEC-217 | scrolling is a rule allowed only at a cell's root, over a camera the cell owns |
| DEC-218 | the camera is an opaque value owned by one module, applied as a pure step after evaluation; the plan records it; it stays within the strip's ends (amended, RV-093 F-9) |
| DEC-219 | the camera follows the recent tile (its "not clamped" part superseded by DEC-218's amendment) |
| DEC-220 | the camera lives in the cell, in memory only; restart does not save it |
| DEC-221 | column width and margin are params of the `run-h` root, not style values |
| DEC-222 | root-only is a trait, guarded by `set-rule`, `cycle-rule` and `group`; the model stays general |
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
  "How far inside the viewport's edge, in pixels, the camera lands a run's
tile it moves, :margin in PARAMS; 32 when unset. Read by the camera step, not
by the rule."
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
`:margin` through `run-margin` from the root's `rule-params` (DEC-206,
SL-019), the same accessor the evaluator uses to hand a rule its params.

| param | domain | default |
|---|---|---|
| `:width` | a real, `0 < width <= 1` | 1/2 |
| `:margin` | a real, `margin >= 0`, in pixels | 32 |

Neither is checked, as `master-ratio`'s `:ratio` is not. A value outside its
domain takes the existing paths: a `:width` that gives an invalid rect makes
evaluation fail, which `evaluate-cell` reports with a warning and answers the
empty plan; a `:width` over 1 overlaps columns; a negative `:margin` lets the
focused tile sit partly off screen. A set-param command with checks is
IMP-019.

At the REPL, on the WM thread like any edit there: `set-rule` writes the
rule; `tree-set-param` answers a new tree, so a param is written through the
cell's tree writer, `edit-tree`:

```lisp
(set-rule 'run-h :root)
(edit-tree (current-cell)
           (lambda (tree) (tree-set-param tree :root :width 1/3)))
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
| `root-only-p` | `t` | new slot, reader `rule-root-only-p`; the commands never apply the rule below the root (§ The root-only refusal); the camera step follows only on such a root (§ The camera) |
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

(defun viewport-edges (viewport)
  "VIEWPORT's left and right edges, rounded inward to whole pixels."
  …)

(defun camera-following (camera rect viewport margin)
  "CAMERA itself when it shows RECT, a canvas rect, wholly inside VIEWPORT.
Otherwise the camera that lands RECT MARGIN pixels inside the edge it crossed,
the margin capped at half the room RECT leaves and never below 0, so a rect
that fits lands wholly inside; a rect wider than VIEWPORT lands with its left
edge at VIEWPORT's. The viewport's edges are rounded inward and the margin
floored, so an integer CAMERA and RECT give an integer camera."
  (let* ((x (camera-x camera))
         (start (ceiling (rect-x viewport)))
         (end (floor (+ (rect-x viewport) (rect-width viewport))))
         (left (rect-x rect))
         (width (rect-width rect))
         (inset (max 0 (floor (min margin (/ (- end start width) 2))))))
    (camera (cond ((and (<= start (- left x)) (<= (+ left width (- x)) end))
                   x)
                  ((or (< (- left x) start) (> width (- end start)))
                   (- left start inset))
                  (t (- (+ left width) (- end inset)))))))

(defun camera-within (camera extent viewport)
  "CAMERA moved the least that shows no space before EXTENT, a canvas rect,
nor after it while EXTENT is wider than VIEWPORT: an extent that fits is seen
from its left edge. The viewport's edges are rounded inward and the bounds
outward, so a tile rounded past a half-pixel end of EXTENT stays in reach, and
an integer CAMERA gives an integer camera."
  …)
```

`camera-following` reads the viewport's edges through `viewport-edges`; the
sketch above inlines them.

In screen terms (`vx`, `vw` the viewport's x and width, `m` the margin,
`left`, `right` and `width` the tile's canvas edges and width):

```
m'      = max(0, min(m, ⌊(vw − width)/2⌋))    the margin the tile has room for

camera' = camera               the tile lies wholly within [vx, vx+vw]
        = left  − (vx + m')    it lies off the left, or is wider than vw (m' = 0)
        = right − (vx+vw − m') it lies off the right

lo      = ⌊x0 − vx⌋                 the strip's first column flush left
hi      = max(lo, ⌈x0 + n·w − (vx+vw)⌉) its last column flush right
camera''= clamp(camera', lo, hi)    kept within the strip (camera-within)
```

where `x0` is the strip's left edge, `n` its column count and `w` the column
width (`run-extent`). The bounds round outward. The
strip's ends sit flush with the padded edge; the margin applies only between
columns; a strip that fits stays at 0 (DEC-218, amended on RV-093 F-9).

The trigger is the viewport's edge, not the margin: columns that fit never
scroll, and a first column whose window sits a gap and a ring inside the
viewport stays flush. The margin applies only on landing, where it shows a
sliver of the neighbour the camera moved towards. The cap, the same capping
`clamp-offset` applies, keeps a column that fits (a `:width 1` column)
wholly in view instead of pushing its far edge off screen.

Four properties follow and are tested (§ Verification):

- **Still when in view.** A tile wholly inside the viewport leaves the
  camera where it is.
- **In view.** After the step the recent tile lies wholly inside the
  viewport, or its left edge sits at the viewport's when it is wider.
- **Idempotent.** Following the same tile from the answer gives the answer.
  A stored plan, a fresh plan and the next replan therefore agree while
  focus and tree stay put.
- **Within the strip.** The camera never shows space before the strip's
  first column, nor after its last while the strip is wider than the
  viewport. Closing the last columns pulls the strip back to its end.

### The step

`show-camera` sits in `plan.lisp` beside `show-floating` and `show-zoom`
(ADR-004 §7: pure steps after evaluation).

```lisp
(defun show-camera (plan previous)
  "PLAN, a rule plan in canvas coordinates, with its tiles and container
entries moved by its camera, and the camera recorded. On a root whose rule is
root-only, a strip, the camera follows the recent tile of PLAN's history from
PREVIOUS (CAMERA-FOLLOWING, in the padded area, with the root's RUN-MARGIN),
and is PREVIOUS when the tree holds no window of the history; either way it
then stops at the strip's ends (CAMERA-WITHIN the root's RUN-EXTENT), so a
strip that fits never scrolls. On any other root it is the origin camera, and
no entry moves."
  …)
```

Its decisions, in order:

| case | camera |
|---|---|
| root rule not root-only | origin camera; entries unchanged |
| root-only, no window of the history in the tree (none focused, or only floats) | `previous`, within the strip (`camera-within` the root's `run-extent`) |
| root-only, recent tile present (hidden or not) | `camera-following previous` its canvas placement rect, then within the strip |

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
- `show-camera` runs only on an evaluated plan, inside `evaluate-cell`'s
  handler, after `evaluate` succeeds. The empty plan (`(make-plan)`: no area,
  a failed evaluation, or the interim plan `replan` and `expect-departure`
  store) has camera nil.
- `replan` stores the plan's camera in the cell when the plan has one. A
  failed evaluation answers the empty plan, so the cell keeps its camera and
  the strip does not jump to the origin (DEC-218's reason for not reading
  the camera back from the stored plan).
- `plan-current-p` gains a `camera` argument and compares it with
  `plan-camera` by `equalp`. `drag-live-p` gains a `:camera` key, passed by
  `drag-live-in-p` and by the test fixture `drag-live-under`;
  `drag-start-site` calls `plan-current-p` directly. Both WM callers bind the
  fourth value of `plan-inputs`. An evaluated plan the cell stores has the
  cell's camera; the comparison states that its screen positions depend on
  it. The empty plan is never current: its tree is nil.
- The camera is per cell and in memory only (DEC-220): a context switch
  keeps it; restart starts every cell at the origin camera. Switching the
  root away from `run-h` stores the origin camera, so switching back starts
  from the origin and follows focus on the first plan, as after a restart.

### What reads the moved plan

Every consumer below reads screen coordinates from the plan and is unchanged.

| consumer | why nothing changes |
|---|---|
| directional neighbours (`plan-neighbour`) | compares centres of `visible-p` tiles; a translation keeps every comparison, and an off-screen tile is still `visible-p`, so navigation reaches it (REQ-013 criteria 1 and 2) |
| render (`render-operations`) | positions each window at its rect; an off-screen column is shown past the output edge |
| chrome: tab bars, rings, selection outline | read `container-entry-rect`, `container-entry-reserve` and window rects (`chrome.lisp:159-195, 528`), and place each surface with `river-node-v1-set-position` (`wm/chrome.lisp:215-226`); a bar moves with its translated entry, off screen with its column |
| pointer hit-test, drag preview and drop | read plan rects, which are where the user sees the windows |
| float lifting (`lifted-box`) | the translated placement as a fraction of the padded area: a lifted window floats where it was on screen when that is in view. A tile outside the viewport gives a box outside it, which `floating-tile` clamps back to the float margin, and that box is stored. The `toggle-floating` command lifts the focused window through `fresh-plan`, whose camera already shows it, so this is a corner case |
| floats (`show-floating`) | appended after the step, scaled onto the padded area: fixed to the viewport |
| zoom (`show-zoom`) | placed in the padded or whole output rect after the step; other entries hidden |
| switcher preview | the seat's history while a switch is pending raises the candidate (`seat-history`, DEC-058), and `plan-inputs` reads it, so the camera follows a previewed window like any focus change; cancelling leaves the camera where it is unless the restored focus is out of view |

### Invariants

- A plan's tiles and container entries are moved by exactly one camera, the
  one it records; floats and zoom are never moved.
- A non-strip root has the origin camera, so every other layout is
  unchanged rect for rect.
- The camera stays an integer slide: placement rects are integers, the
  viewport's edges are rounded inward and the margin is floored. Plans stay integer (`sendable-rect`).
- Only `replan` writes the cell's camera; a failed evaluation leaves it.

<!-- doctrine:section sec-guard -->
## The root-only refusal

### Where a rule reaches a container

| path | layer | root-only rule below the root |
|---|---|---|
| `set-rule` | command | refused with a warning |
| `group` | command | refused with a warning |
| `cycle-rule` (and `cycle-root-rule`, which calls it on the root) | command | skipped: never offered |
| `tree-move`'s root wrap (`wrap-root`) | model | not wrapped: a move across the strip with no place does nothing (DEC-222, amended) |
| `tree-set-rule`, `tree-group`, the `container` constructor | model | not checked |

The user-facing paths guard; the model stays general (DEC-222), except in
`wrap-root`, the one model path a shipped command reaches that would nest the
root. No shipped command nests a `run-h`. The
one known unguarded path is ADR-005's output-loss graft, which is unbuilt and
must not nest a strip root when it is built (DEC-220).

### Knowing the root

The rule commands edit the current cell. `edit-tree` calls its function on
the cell's stored tree (`edited-tree`, `cell.lisp:103-106`), and both of
`edit-command-container`'s paths (`edit-container` with a target,
`edit-through-selection` without) resolve the target container inside that
same tree before any copy. So the container a command's function receives is
the root exactly when it is `eq` the tree the cell held when the command
began. Each command reads that tree **once, before the edit**, and passes
`root-p` down; nothing reads WM state inside the edit.

### The refusal

One predicate in `commands.lisp`, shared by `set-rule` and `group`:

```lisp
(defun root-only-refused-p (rule root-p)
  "True, after a warning, when RULE is root-only and the container it is aimed
at is not a cell's root (ROOT-P false)."
  (when (and (rule-root-only-p rule) (not root-p))
    (warn "orrery: ~(~A~) is allowed only at a cell's root; nothing changed."
          rule)
    t))
```

- **`set-rule`** binds `root` to the current cell's tree, then edits with
  `(lambda (container) (if (root-only-refused-p rule (eq container root))
  container (container-with-rule container rule)))`. An edit that returns
  the same container changes nothing in the tree.
- **`group`** always makes a new container below the root, so it asks
  `(root-only-refused-p rule nil)` before editing and does nothing when
  refused.

### Cycling skips

`cycle-rule` steps through the rules it may offer, so it never needs to
refuse. `next-rule` gains `root-p`:

```lisp
(defun next-rule (rule root-p)
  "The rule after RULE among *RULES*, wrapping; the first when RULE is not
listed. Below the root (ROOT-P false), root-only rules are not offered."
  (cycle-after (if root-p *rules* (remove-if #'rule-root-only-p *rules*))
               rule))
```

`cycle-rule` reads the root as `set-rule` does. With `run-h` out of
`*rules*`, nothing changes in practice; a user who lists a root-only rule
there gets it at the root and never below it, so cycling never stalls on a
refused step.

Cycling from a `run-h` root moves to the first listed rule; the camera step
then sees a non-strip root and answers the origin camera, so the layout
returns to the viewport in one plan.

<!-- doctrine:section sec-impact -->
## Code impact and governance

### Code impact

| path | change |
|---|---|
| `src/model/camera.lisp` (new) | the `camera` struct, `origin-camera`, `camera-rect`, `viewport-edges`, `camera-following`, `camera-within` |
| `orrery.asd` | `camera` after `geometry` in the model module; `t/camera.lisp` in the unit tests |
| `src/model/rule.lisp` | `rule-traits` gains `root-only-p` and `rule-root-only-p`; `placement-with`; `hidden-placement` calls it |
| `src/model/builtin-rules.lisp` | `run-width`, `run-margin`, `run-column-width`, `run-extent`, `run-h`; `run-h`'s traits |
| `src/model/direction.lisp` | `wrap-root` refuses a root-only root (DEC-222, amended; RV-093 F-2) |
| `src/model/resize.lisp` | `run-move-edge` |
| `src/model/plan.lisp` | the plan's `camera` slot, named in `plan-with`; `container-entry-with`, with `hidden-entry` calling it; `show-camera`, which keeps the camera within the strip in both branches; `plan-current-p` compares the camera; the header lists the new slot |
| `src/model/drag.lisp` | `drag-live-p` takes `:camera` and passes it on |
| `src/wm/cell.lisp` | the cell's `camera` slot and reader; `evaluate-cell` and `replan` take the camera and run `show-camera`; `replan` writes the cell's camera; the header names `replan` as its only writer |
| `src/wm/wm.lisp` | `plan-inputs` answers the cell's camera as its fourth value |
| `src/wm/drag.lisp` | `drag-live-in-p` and `drag-start-site` bind and pass the camera |
| `src/commands/commands.lisp` | `root-only-refused-p`, used by `set-rule` and `group`; `next-rule` takes `root-p` and skips root-only rules below the root; `set-rule` and `cycle-rule` read the root once before the edit |
| `src/packages.lisp` | `orrery.model` exports `run-h`, `run-width`, `run-margin`, `run-extent`, `rule-root-only-p`, `rule-traits-root-only-p`, `run-move-edge`, `origin-camera`, `camera-rect`, `camera-following`, `camera-within`, `plan-camera`, `show-camera` (the test package uses `orrery.model`, as it does for `clamp-offset`); `orrery.wm` exports `cell-camera`; the `orrery` facade exports `run-h` beside `share-h`; the REPL docstring names `run-h`, its params, `:last`, and the fresh-image line |
| `t/camera.lisp` (new), `t/rules.lisp`, `t/plan.lisp`, `t/neighbour.lisp`, `t/commands.lisp`, `t/cell.lisp`, `t/properties.lisp`, `t/direction.lisp` | the tests of § Verification; `t/direction.lisp` holds the strip moves, the root-wrap row among them |
| `t/fixtures/plans.lisp` | `camera-at`, `camera-slide`, `*strip-area*`, `strip-style`, `*strip*`, `strip-plan` |
| `t/layers.lisp` | `*facade-exports*` gains `run-h`: `facade-exports-public-api` asserts the facade exports exactly that list |
| `t/drag.lisp`, `t/fixtures/drags.lisp`, `t/fixtures/wm.lisp` (`outline-wm`), `t/chrome-applier.lisp`, `t/plan.lisp`, `t/cell.lisp`, `t/commands.lisp` | callers of `plan-current-p`, `drag-live-p`, `evaluate-cell` and `plan-inputs` pass the camera |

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

- **river places a window, and a chrome surface, past the output edge without
  complaint.** Windows and chrome (tab bars, rings, the selection outline)
  are placed by the same set-position request. SL-016's float overhang
  relies on it; the hand check in § Verification confirms it for whole
  columns and their tab bars.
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

- `gen-tree-literal` (`t/properties.lisp`) gains `:root-rule`. It applies
  to the root container only; every container below draws its rule from
  `:rules` as today, and when absent the root does too. The root's params
  come from `random-params` for its rule, which gains a `run-h` case that
  sometimes gives a `:width` in its domain (`0 < width <= 1`) and a
  `:margin` from 0 to 64.
- `t/fixtures/plans.lisp` holds the camera helpers `camera-at` and
  `camera-slide` (the camera constructor is not exported) and `*strip*`: five
  columns of a third of the viewport, the fourth a tab group, under
  `strip-style`. `t/cell.lisp`'s `strip-wm` is a WM whose cell is a six-column
  strip.
- `run-h` does **not** join `*built-in-rules*` (`t/fixtures/rules.lisp`).
  That list fans generic tests out over rules at any depth, and its
  properties assert that no two tiles share a pixel, which a nested strip
  breaks by design.

### Tests by module

| module | test (behaviour) |
|---|---|
| rule | `run-h` gives every child the same width, `:width` of the rect, and the full height, left to right from the rect's left edge |
| rule | `run-h` ignores weights; columns past the rect's right edge are placed, not dropped |
| resize | growing or shrinking a column of a `run-h` root changes nothing |
| resize | a `share-v` inside a column still trades its own vertical edges |
| camera | a rect wholly inside the viewport leaves the camera where it is, even within the margin of an edge (two columns that fit never scroll) |
| camera | a rect off the left lands with its left edge the margin inside the viewport's left edge |
| camera | a rect off the right lands with its right edge the margin inside the viewport's right edge |
| camera | a rect that fits but has less room than two margins lands wholly inside, its margin half the spare room (a `:width 1` column fills the viewport) |
| camera | a rect wider than the viewport lands with its left edge at the viewport's |
| camera | the origin camera moves no rect |
| camera | `camera-within` leaves a camera inside the strip's ends, pulls one past them back, and holds a strip that fits at 0 |
| plan | on a `run-h` root, tiles and container entries (rect, reserve, content) move by the recorded camera; floats do not |
| plan | on any other root the camera is the origin and the plan equals the unshown plan |
| plan | with no window of the history in the tree, the previous camera is kept |
| plan | `plan-current-p` is false for a plan recorded with another camera |
| neighbour | from the focused column, the neighbour to the right is reached when it lies off screen |
| direction | a horizontal move on a `run-h` root swaps columns along the strip |
| direction | a vertical move across a `run-h` root never wraps it (RV-093 F-2) |
| cell | after `replan` with focus on an off-screen column, the next plan from `plan-inputs` is current for the stored one and the focused tile is in view |
| cell | a failed evaluation between two good ones leaves the strip where it was, not at the origin |
| commands | `set-rule 'run-h` on a non-root container warns and changes nothing; on the root it sets the rule |
| commands | `group` with `run-h` warns and changes nothing |
| commands | `cycle-rule` from a `run-h` root moves to the first rule of `*rules*` (bound by the test) |
| commands | with a root-only rule bound into `*rules*`, `cycle-rule` below the root steps past it and keeps cycling; at the root it offers it |
| commands | with the context's policy `:last`, a new window becomes the root's last column |

### The property

Over `run-h`-rooted trees from `gen-tree-literal :root-rule 'run-h
:allow-empty nil` (so the tree holds a window), random areas and previous
cameras, and a history that **leads with a window of the tree** (any other
windows after it), four things hold after `show-camera`:

1. **In view.** The recent tile's rect lies wholly inside the viewport, or
   its left edge sits at the viewport's when it is wider.
2. **Still when in view.** When the recent tile already lay wholly inside
   the viewport under the previous camera, and that camera was within the
   strip's ends, the camera is unchanged.
3. **Idempotent.** Showing the same canvas plan from the answer's camera
   gives the same camera.
4. **Within the strip.** The camera lies within the strip's ends, bounds
   rounded outward: a strip that fits stays at 0.

Two wrong candidates must fail: a `show-camera` that never moves the camera
fails (1) whenever the recent tile starts out of view, which the history
leading with a tree window makes reachable; and the margin-triggered rule
this design replaced fails (2) for a first column whose window sits within
the margin of the viewport's edge. Clause 4 was added in the audit (RV-093
F-9): without the clamp, an end column landed the margin inside the edge and
the strip scrolled past its ends.

### Gates

- Unit and integration suites green; zero warnings (POL-001).
- The default-perturbation run green (POL-002). It gains no row: `*rules*`
  and the style are unchanged.
- **By hand on river** (VH, verified by the user): set a root `run-h` with
  more columns than fit, one of them `tabbed`; walk focus off both edges;
  the strip follows, and windows and the tab bar past the output edge are
  placed without complaint.

