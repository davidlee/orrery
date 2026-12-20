# IMP-109: Move a floating window with the pointer

The first small piece of IMP-091 (slice B of the floating split), taken on its
own because it is one gesture, one new drag kind and about forty lines. SL-016
gave us floats you cannot touch: `hit-tile` already returns the topmost float,
and `drag-start-site` already finds it, but `start-drag` throws it away. This
takes that away-throw and turns it into motion.

Not a slice. Sketch agreed with the user 2026-12-07:

> "you can drag around a floating window" — no resize, no drag handlers, worry
> about the z-axis later if it's not done.

## The gesture

`Super+MouseLeft` (the primary drag). What it does follows what is under the
pointer, which is how the gesture already reads:

- over a tile — swap, as today;
- over a float — **move it**, new.

`Super+MouseRight` (secondary drag, `drag-resize`) keeps refusing a float: a
box resize is IMP-091's.

## Shape

Reuse the one drag lifecycle (SL-012). A move is a third kind, not a second
path.

- **`src/wm/drag.lisp` — the site chooses the kind.** `start-drag` computes the
  site and currently sets `window` to NIL for a float. Instead: a float site
  turns a `:swap` request into `:move`, and still refuses a `:resize` request.
  That is the whole of the choice, in one place.
- **The grab box comes from the drag's own plan.** `plan-floating` already
  holds `((child . box) ...)`, so a reader `plan-box (plan window)` beside
  `plan-layer` gives the box at the grab without a new drag slot.
- **`src/model/plan.lisp` — the arithmetic.** `moved-box (box plan dx dy)`:
  shift the box by `dx / padded-width`, `dy / padded-height`, then take it back
  through `floating-tile` and `rect-fraction` so the DEC-185 margin holds in
  the stored box. No dead zone: the box never exceeds the clamp, so dragging
  back re-enters at the pointer, not after the same travel again. Always
  recomputed from the grab box and the total delta, so nothing compounds.
- **`src/wm/drag.lisp` — the step.** `drag-step-live` gains the move: write
  `(setf (floating-box cell window) (moved-box grab-box plan dx dy))`. No tree
  write, no new dirty bit: river's `op_delta` already arrives as a mailbox
  message in a manage sequence, and `arrange` runs at the end of that same
  sequence, replanning from `floating-input` (which reads the box) and rendering
  it. Exactly how a resize step is rendered today.
- **Liveness, per kind.** A move owns the box, as a resize owns the tree. So
  the premise for a move is membership in the floating input — the analogue of
  `lineage` in the tree — not `plan-current-p`, which the drag itself falsified
  by writing the box. Concretely: `drag-live-p` (model) reads the premise by
  kind with an `ecase`, a move testing the floating input and a resize or swap
  the plan as before; `drag-live-in-p` (wm) applies its `same-tiles-p` guard
  only to a swap, since only a swap acts on tiles. A move therefore survives a
  foreign float change too: nothing it does depends on the others.
- **Chrome.** `swap-outlines` and `running-swap-drag` already key on `:swap`, so
  a move draws no outlines and pins no focus behaviour. No change.
- **Naming.** `drag-swap` would now move a float on `Super+MouseLeft`. The
  command is `drag-under-pointer` ("drag the thing under the pointer"), binding
  unchanged. `drag-window` was the proposal, but the drag struct already has a
  `drag-window` reader and the `orrery` package `:use`s both it and the
  commands, so a command of that name is a package name conflict.

## The z-axis

Stacking is free, focus is not. Floats stack by focus recency in
`show-floating`, and `raise-operations` raises them in plan order, so a focused
float is a front float and there is nothing to order by hand.

But grabbing does *not* focus by itself (found on review of the landed change,
see below): river sends `window_interaction` to the WM only for a press no
binding claims. Our `Super+MouseLeft` *is* a binding, so a press over an
unfocused float dragged it while it stayed behind the focused one. So the grab
takes the focus itself, `click-focus` — the very call river's interaction posts,
so a press that drags and a press that clicks mean one thing: the pointer went
down on this window. It is the *press* that takes it, not the drag: taken
after the site is found, before the kind decides whether anything can follow.

That makes the focus an input the drag writes at its start, which the drag's own
premise would then see as broken: the rendered plan is stale the moment the
grab raises the window. So `start-drag` holds a `fresh-plan` of the state the
grab leaves, not the rendered plan it hit-tested (the plan `arrange` stores
later in the same sequence). The premise stays whole — a *foreign* focus change
mid-drag still ends the drag.

## Tolerated, with eyes open

- **DEC-187** says "a drag on a float does nothing until slice B". This is slice
  B's first half; that line becomes false and is IMP-091's to rewrite when its
  slice runs. Recorded, not fended off.
- A zoom or fullscreen arriving mid-drag moves a box nobody can see, and an
  output change scales the fractions under the drag. Neither breaks the box;
  both end when the drag's premises do.
- The box is stored un-resized but clamped in position only: a move never
  changes width or height, so `floating-tile`'s rounding cannot creep the size.

## Tests

Behaviour, in `t/drag-session.lisp`, on the fixtures that already exist
(`grab-ready-wm` takes `:floating`, `evaluated-plan` takes `:floating`):

- a primary press over a float starts a `:move` drag and sends
  `op_start_pointer`; over a tile it still starts `:swap`.
- a secondary press over a float starts nothing.
- a step moves the box by the fraction of the padded area, and the manage that
  the step lands in renders the float at the moved tile.
- the drag survives several steps (liveness under its own writes) and ends on
  release.
- a context switch, or an unfloat of the grabbed window, ends the drag at the
  next manage.
- a drag past the margin keeps `style-float-margin` inside the area, and a drag
  back re-enters without a dead zone.

`just gate` (unit + zero-warning lint) is the gate. An integration gesture in
`t/drag-headless.lisp` is optional, not required by POL-002.

## Landed

Change `wuwrunzosrmz` (`0a2227a2`, 2026-12-08). What the sketch did not
foresee:

- **The clamp is a visibility rule, not an inside-the-area one.**
  `clamp-offset` keeps the float margin *of the area visible in the rect*, so a
  float may hang over the edge. `moved-box` reads the clamped tile back, which
  is what makes the stored box agree with what is on screen: a drag past the
  clamp leaves the box where the float was shown, and a step back to the grab
  point restores it exactly. The card's "the box never exceeds the clamp" is
  true of the read-back, not of the pointer's travel.
- **`moved-box` takes the geometry, not the plan:** `(box area style dx dy)`, so
  the model stays free of WM state and the wm's `move-float` reads `plan-inputs`
  — the *current* area and style — while the box comes from the drag's plan.
- **`clamped-tile` fell out of `floating-tile`**, so the tile a box gives and
  the clamp a moved box is read back through are one function.
- **Files:** `src/model/plan.lisp` (`clamped-tile`, `plan-box`, `moved-box`),
  `src/model/tree.lisp` (`floating-input-entry`), `src/model/drag.lisp`
  (the kind premise, docstrings), `src/wm/drag.lisp` (`start-drag`'s site
  choice, `move-float`, `drag-step-live`'s `:move`), the command rename.
- **Tests:** five in `t/drag-session.lisp`: the move's site, the tile following
  the pointer by (100 50), survival across its own steps and its release, the
  unfloat that ends it, and the clamp with no blind zone. The move tests fail
  with the site choice reverted.

## Landed, second pass

Change `tbnwzkyuxyz`, 2026-12-08, on the user's report that a drag of an
unfocused float left it under the focused one. `click-focus` in `start-drag`
(before the drag is stored), and the drag's plan re-evaluated through
`fresh-plan` after it; `grab-ready-wm` takes `:focus`, which the tests need.
Five checks: a resize grab and a swap grab each take the focus, and a grab of a
float below another takes the focus *and* the point they share now hits it
(z-order by plan order, read through `hit-tile`).

Third pass, same day: the focus belonged to the press, not the drag. Placed
inside `when`, only a drag that actually started focused anything, so
`Super+MouseRight` over a float — a press the gesture has nothing for — was
still dead. `click-focus` moved out to the site, before the kind decides. One
more check: a refused secondary press over a float focuses it. (A tile press is
never dead: `grid-edges` gives every point of a tile an edge, so the refused
case is only the float.)

## After this

IMP-091 keeps: resize (secondary drag), the keyboard move/resize keys CON-001
requires with it, dialogs floating by default, `dimensions_hint` placement,
`window-center`, whether the clamped box is stored, and whether a float is told
it is not tiled.

## Relations

- Part of IMP-091's criterion 2. Concerns REQ-016 (criterion 2, the move half).
  Follows SL-016, which built the boxes this moves; reuses SL-012's drag
  lifecycle.

## Superseded (SL-040, 2026-12-20)

Moving a float is now one state of the `:move` carry (DEC-371).
