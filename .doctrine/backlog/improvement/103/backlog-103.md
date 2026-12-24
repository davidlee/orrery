# IMP-103: Animation: a pure motion layer over the plan — time in, a frame's operations out

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-07 from a research/discussion turn with the user: orrery has no
animation of any kind (nothing in `src/`), the user wants it eventually, and the
shape asked for is a pure function of time that emits updates. Preliminary
research is done — protocol surface, river's source, the seam in this code
base, and a first cost measurement. What remains is a slice.

## The shape in one paragraph

`evaluate` already gives a time-free *target* plan. A motion layer holds one
record per window — `(from to start duration easing)` — and a pure
`at(motions, target, now)` turns that target into the plan this frame draws.
Everything downstream (`render-operations`, `desired-chrome`,
`raise-operations`) then needs no change at all, because they all take a plan.
Time-driven, not tick-counted: `at` reads an absolute clock, so dropped or
coalesced ticks change nothing but the sampling rate.

## What river allows

Pinned river `f2be3c4dd2353e0a7f6d3bfc36942325878f3426` ("0.6.0-dev", flake
input), `river-window-management-v1` version 7.

| want | verdict | mechanism |
|---|---|---|
| move a window every frame | yes | `river_node_v1.set_position`, rendering state |
| many windows move as one frame | yes | all rendering state applies atomically at `render_finish` |
| z-order during motion | yes | `place_top` / `place_above` / `place_below` |
| reveal, wipe, slide-in masks | yes | `river_window_v1.set_clip_box` / `set_content_clip_box`, window-local, hard-edged |
| clip a window to its cell or the on-strip rect | yes | the same boxes, translated by `(rect − window origin)` |
| fade a border, animate its width | yes | `set_borders` is rendering state, RGBA + width |
| WM overlays that move with it | yes | `river_shell_surface_v1` + own node; `sync_next_commit` makes the surface commit frame-atomic with the positions |
| resize a window every frame | **no** | `propose_dimensions` is *window-management* state: needs a manage sequence, waits for the client, and the client picks its own size (foot snaps to cells) |
| fade window content | **no** | no alpha anywhere in the protocol |
| scale, transform, genie, snapshot cross-fade | **no** | nothing in the protocol |

## Clip boxes: the only mask

`river_window_v1` carries two rect clips, both *rendering* state (`ensureRendering()`),
so they are per-frame and free of client round-trips. River intersects them
(`Window.applySurfaceClip`), disables the surface tree outright when two
non-empty boxes are disjoint, and in `drawBorders` truncates each of the four
border edges against `set_clip_box` while placing them around the
`set_content_clip_box` intersection.

- Coordinates are relative to the **window's top-left**. `x`/`y` may be
  negative; only `width`/`height` must be ≥ 0, and 0 disables that box.
  Both may be enabled at once.
- `set_clip_box` clips content, borders and decoration surfaces;
  `set_content_clip_box` clips content only, and borders are re-placed around
  the intersected box.
- Both are ignored while the window is fullscreen.
- **No soft mask.** A rect intersection only: no gradient, feathered edge,
  rounded corner or alpha ramp. A clip gives a *hard* wipe, which is not a fade.
- **Windows only.** No clip exists on `river_shell_surface_v1`, layer surfaces or
  node objects. Our chrome is drawn by us, so we clip it by drawing less.
- **Popups escape.** River clips the xdg subsurface tree; `popup_tree` is a
  sibling and stays unclipped — menus and tooltips stick out by design.
- **Not a screen-space mask.** The box moves with the window, so "mask window X
  against rect R" means sending `(R − X.origin, R.dims)` every frame.
- **Input probably ignores it.** The clip reaches the scene as
  `wlr_scene_subsurface_tree_set_clip`, which wlroots consults at render time;
  hit-testing walks the surface tree. Expect clipped-away pixels to still take
  clicks, and verify before relying on a clip box as a mask.

Worth doing whether or not motion happens: a per-window clip rect derived in the
plan is the natural home for IMP-052's on-screen/clipped/off-screen
classification and the honest fix for IMP-102's off-strip bleed. One new
operation from `render-operations`, one request in the applier.

## What a frame costs

There is no "render now" request. The only WM-initiated wake is `manage_dirty`,
and it buys a whole sequence:

```
manage_dirty → manage_start → (manage_finish) → render_start → (render_finish)
             → river applies the scene → output page flip at the next vblank
```

Facts from river's source (`river/WindowManager.zig`, `Output.zig`,
`XdgToplevel.zig`, `Window.zig`):

- Rendering state is applied at `render_finish` into the wlroots scene;
  `Output.renderAndCommit` runs on the output frame event and returns early
  unless `scene_output.needsFrame()`. So pushing faster than the refresh is
  harmless but wasted — river clamps to vblank, last frame wins.
- `manage_dirty` sets `dirty_lazy` and adds one idle callback: **several ticks
  coalesce into one sequence**. Hence time-driven sampling, never a tick count.
- `manage_finish` waits on tracked configures (real size changes) with a 100 ms
  timeout (`startTimeoutTimer(wm, 100)`) before `render_start`. A frame that
  needs a resize stalls, and river holds input until `render_finish`
  (`processEvents`). This is the second reason not to animate sizes.
- `propose_dimensions` with an unchanged size marshals and is then dropped by
  `needsConfigure` (scheduled vs sent) — no client configure. Orrery already
  proposes every window every manage.
- `wp_presentation` *is* a global, so real vblank timestamps are obtainable, but
  only from a surface that is actually presented. `set_presentation_mode(async)`
  exists and tears.

## Where it goes in orrery

The seam is one function wide, because geometry is a value end to end.

- **Touched (3 functions):** `orrery.wm:arrange` (retarget after `replan`),
  `orrery.wm:render` (draw the frame plan, pruned against live windows),
  `orrery.wm:wm-desired-chrome` (chrome follows the frame plan for free).
- **State (2 slots):** the motions map and the frame plan, on the WM or beside
  `cell-%plan`. `cell-plan` must stay the time-free *target*: `plan-current-p`
  and `drag`'s `same-tiles-p` compare stored plans and rely on that.
- **New:** `src/model/animation.lisp` (motion record + easings, pure);
  `src/wm/motion.lisp` (state, advance, `motion-live-p`); a frame ticker in
  `src/session/` following the blessed pattern — post a closure, then
  `send-manage-dirty` (ADR-002; `orrery.session:send` already does this).
- **Untouched:** `evaluate`, tree, rules, geometry, drag model, chrome model,
  hit-test, control socket, commands, keys, river adapters.
- **Tests:** a `wait-for-settled` helper in `t/fixtures/waiting.lisp`; the
  request observer already brackets manage/render sequences and timestamps
  entries, so "which `set_position` requests did this frame carry" is
  assertable today. The pure layer needs no compositor.

## Sketch

```lisp
;; src/model/animation.lisp — no clock, no I/O, no WM state.
(defstruct (motion (:copier nil))
  (from nil) (to nil) (start 0d0) (duration 0d0) (easing #'linear))

(defun motion-at (motion now)            ; a rect; exactly TO once settled
(defun motion-live-p (motion now))       ; settled motions drop out of the map
(defun motion-retarget (motion to now)   ; from := motion-at now; start := now
(defun advance (motions plan now))       ; → (values motions frame-plan)
```

`motion-retarget` taking the *current* value rather than the old target is what
makes interruption smooth, and is the whole argument for purity. Easings are
closed forms: `linear`, `cubic-out`, `expo-out`, `smoothstep`, critically
damped spring. Nothing has to be borrowed.

Rounding stays at one boundary: `orrery.model:sendable-rect` is the only place
integer rects are enforced, so the frame plan is integer by construction.

## Measured (this checkout, SBCL, 15 windows)

| call | cost |
|---|---|
| `evaluate` | 2.5 µs |
| `render-operations` | 1.5 µs |
| `desired-chrome` | 1.0 µs |

The pure layer is free at 60 Hz. The open question is the rest of a sequence:
the eight `reconcile-*` steps (all equality-guarded, but `reconcile-bindings`
allocates two lists per seat per sequence), `state-snapshot` in
`publish-state` (allocates per manage; contains no geometry, so
`snapshot-equal` holds and no subscriber is notified), and libwayland
marshalling. Measure with IMP-050's timing harness before optimising anything.

## The idiom that follows

No alpha, no scale, no snapshot ⇒ **slide and cut, not morph**. Animatable:
swaps and reorders, displacement growth, drag-follow, focus rings and selection
outlines, camera scroll, border colour, and hard-edge reveals via the clip
boxes. Not animatable, and shouldn't be attempted:
window appearance and disappearance, zoom, fullscreen, context switch — those
are show/hide pops. `chrome-operations` already diffs to `:move` for an origin
change and `:draw` only for a size or picture change, so a ring sliding with
its window costs one `set_position` and no shm repaint.

The highest-value target is not the flashy one: **camera scroll**. SL-020 /
IMP-101 lands the camera as a cell-owned, plan-carrying displacement that
deliberately teleports; easing that offset is the same seam and is what makes
scrolling read correctly.

## Open decisions for the design phase

1. Tick source: monotonic timer at the output refresh (bind `wl_output` — not
   bound today, so no refresh rate is known) versus a 1×1 presentation-clock
   surface for real vblank timestamps. Start with the timer; a 1×1 dot is a
   hack to be justified, not assumed.
2. Does hit-testing (`hit-tile`) follow the target or the frame plan? Proposal:
   the target — clicks go where the window is going.
3. Which transitions animate, and the dragged window is authoritative: drag
   already streams positions at pointer rate through `manage`, so a tween on
   top of it would fight the pointer.
4. Motion identity per window; windows appearing this frame pop in at target.
5. Does a tick run the full `manage` or a lean animation path? A second code
   path costs coupling; only take it if the measurement says so.
6. Durations and easings as style values (a `motion` policy keyed by transition
   kind), or WM variables. Style is the natural home, but see the pitfall below.
7. Does chrome lag its window by one frame, or move with it? With it, by
   construction (`sync_next_commit`).

## Pitfalls

- **Naming collision.** "Shown plan" already means the plan after marks and zoom
  (DEC-137: "render uses the shown plan"). Name the animated one something else
  — `frame plan` or `presented plan` — or the two will be confused forever.
- **POL-002.** The perturbation run perturbs every shipped default in turn. A
  non-zero default duration will animate under it; either ship 0 by default or
  make the tests wait on quiescence rather than on a settled rect.
- **Stale frame plan.** `render` hides live windows the plan omits, but a frame
  plan that still names a window river has closed would reach a dead proxy:
  prune against live windows before drawing.
- **Plan invalidation.** `cell-%plan` is emptied aggressively on edits
  (`expect-departure`, `cell-remove-windows`). The motions map must tolerate its
  target vanishing mid-flight.
- **Don't interpolate inside `evaluate`.** Time would become a layout input and
  `plan-current-p` / `same-tiles-p` would replan and mis-dedupe every frame.
  SL-020's camera belongs in the plan because it is layout semantics; motion is
  presentation and must sit after it.

## First steps for the slice

1. `src/model/animation.lisp` + unit tests: easings, settle, retarget mid-flight,
   advance over an empty map (red/green/refactor, no compositor).
2. Wire into `arrange`/`render` behind a style duration of 0, with one integration
   test that a swap produces intermediate `set_position` requests and a settled
   final frame.
3. Measure a real 60 Hz run of a full `manage` before deciding on a lean path.

## Related

- IMP-101 / SL-020 — camera seam; the likely first real consumer.
- IMP-052 — plan area and on-screen/clipped/off-screen classification: says which
  placements are worth animating, and is where a per-window clip rect belongs.
- IMP-102 — off-strip windows bleeding onto an adjacent output: the clip boxes
  are the honest fix.
- IMP-088 — the shown-plan/rule-plan seam drag-finish left behind; same naming
  territory.
- IMP-050 — headless timing harness, for measuring sequences.
- IDE-001 — WM-drawn chrome and overlays (the surfaces that animate cheaply).
- ADR-002, ADR-003, ADR-004 — the threading, layering and plan invariants this
  design leans on.

## From SL-022 (2026-12-09)

Render already sends `:show`, `:position` and a `:clip` (the content clip box)
for every visible window, each frame, with no stored state (DEC-226). A motion
layer that hands render an in-between plan gets a correct clip on every frame
for free. A reveal sweep is the same request with a growing rect. Input follows
the clip (QUE-011), so a half-revealed window takes presses only where it shows.
The clip is a hard edge: no feathering and no rounded corners
(`mem.river.clip-boxes`).

## Delivered by SL-037 (2026-12-17): camera scroll

A scrolling strip now slides. The seam is the frame plan, `frame-plan` in `src/model/plan.lisp` (DEC-329),
and the ticker in `src/session/ticker.lisp` wakes the WM for each frame (DEC-341). Render alone moves the
strip (DEC-338). Where the text above differs from this, SL-037's design is right. In particular, the
pointer hits the frame plan and not the target (DEC-332), and the frame plan is never stored.

What remains is motion of single windows: swaps and reorders, displacement growth, focus rings and
outlines, border colour, and reveals by the clip boxes. None of it is shaped.

## Prototyped by SL-047 (2026-12-22): accordion fold by mask

Accepted by the user and live. A focus change in an accordion folds the old child
and unfolds the new one by the content clip, 220 ms `:expo-in-out` by default
(`:duration` / `:easing` in the accordion's params). It is the first reveal by the
clip boxes, and it confirms the shape above for one more motion: render evaluates
the cell again with each accordion's child edges eased (`fold-after`,
`call-with-folds` in `src/model/animation.lisp`), so the clip and the chrome come
from one plan and stay pixel-synced by construction. A client is never resized in
mid-fold: `arrange` now proposes from the target tiers, not the frame plans.

Gaps it leaves, for whoever shapes the motion layer properly:

- `*frame-placements*`, a special variable that reaches into `rule-placements`.
  The fold state belongs in the plan inputs.
- An accordion's cell is evaluated twice per manage, and once per frame while a
  fold moves. Measured 2026-12-25: 9 microseconds an evaluation, so not a gap.
- An accordion that is itself moved or resized is drawn in place (DEC-488). Easing it
  needs its neighbours to move too, which is this item's subject.
- An accordion holding a container snaps: its subtree would be squeezed.
- Invalid settings warn from inside evaluation, not from the WM as a strip's do.

Evidence and the reviewer's brief: `.doctrine/slice/047/notes.md`.
