# Execution plan: accordion fold animation

## Standing rules

- **Where:** a jj workspace of its own (`PROTOTYPE.md`). Nothing reaches the live
  session before step 4.
- **Gate:** `nix develop -c just gate` at the end of each step; `just perturb`
  before review. Red, green, refactor.
- **Commit** each step, code and `.doctrine` apart, by explicit path. Notes in
  `notes.md`; correct `design.md` where the code proves it wrong.
- A name ending in `?` is proposed.

## Step 1. The tween, pure (done 2026-12-22)

- `:cubic-in-out` in `easing-remaining`.
- `edges-at?`, `fold-placement?`, `fold-after?` in `src/model/animation.lisp`.
- Accordion `:duration` / `:easing` defaults; invalid ones warn and snap, as a
  run's do.

**Done when** tests show: edges abut and sum exactly at every instant; the
motion ends at the target, exactly, at `duration`; a retarget mid-fold starts
from the drawn edges; a child crossing the strip height switches form, and no
open child has zero content height; a count change snaps.

## Step 2. The frame plan (done 2026-12-22)

- `*frame-placements?*` in `rule-placements`.
- A pure frame evaluation: inputs, previous fold records, instant → frame plan
  and next records.

**Done when** a test evaluates an accordion mid-fold and finds, in one plan, a
window's clip-box rect and its title bar abutting with no gap or overlap, at
several instants; and at rest the frame plan equals the target plan.

## Step 3. Render drives it (done 2026-12-22)

- `wm-drawn-folds?`, advanced in `advance-strips`; `cell-frame-plan` composes
  fold then slide; `signal-motion` counts folds.

**Done when** the gate is green, and a nested session shows a fold over
several frames (screenshots).

## Step 4. Look at it

Nested session with the user, then promote on their word. Tune, record in
`notes.md`, harvest onto IMP-103.
