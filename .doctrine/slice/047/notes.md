# Notes: accordion fold animation

## Step 1. The tween, pure (done 2026-12-22)

- `easing-remaining` knows `:cubic-in-out`; `*easings*` lists the valid ones and
  `invalid-motion-params` reads it. `run-easing` takes a default, so the accordion
  shares `run-duration` / `run-easing` with a run (`:cubic-in-out` for a fold).
- A fold reuses the strip's `motion`, one per edge. Two edges that move alike
  round alike (`motion-offset` rounds the offset, not the position), so a strip
  between them stays exactly a strip. The design said "each edge rounds once";
  this is how.
- `fold-placement` (builtin-rules) is now the one constructor of an accordion
  child's placement: open with a strip-high title when taller than a strip, else
  a folded strip. `concertina` and the tween both use it.

## Step 2. The frame plan (done 2026-12-22)

- `*frame-placements*` in `rule-placements`, applied in the rule's own space,
  before the outsets. `call-with-folds` binds it; it returns the folds drawn.
- `foldable-p`: an accordion with an id whose children are all windows.

## Step 3. Render drives it (done 2026-12-22)

- `advance-folds` re-evaluates a shown cell under its folds when its target plan
  changed or a fold moves; otherwise it keeps the entry. `cell-frame-plan` draws
  the folded plan while a fold moves, the target otherwise, then the strip offset.
- One clock reading per render: `advance-motion` reads it and passes it to both
  steps (an existing test caught the second read).
- **Corrected in the code:** `arrange` proposed sizes from `wm-tiers`, the frame
  plans. Harmless while a frame only shifted x; with folds, every ticker manage
  proposed the folding client an in-between size, and foot scrolled its top rows
  away. Seen in a screenshot, then pinned by
  `a-manage-in-mid-fold-proposes-only-the-target-sizes`. `arrange` now reads
  `target-tiers`.
- Evidence: headless river, foot ×3, a 1600 ms linear fold captured with grim every
  250 ms. Each client stays top-anchored; seams between client, border, strip and
  title are clean at 3× zoom.

## Step 4. Looking at it (from 2026-12-22)

- The user, live: wants more easing. 180 ms of cubic in-out is ~11 frames and read
  as near-linear. Now **220 ms, `:expo-in-out`** by default for an accordion (the
  strip keeps 180 ms `:cubic-out`). `run-duration` takes a default, as
  `run-easing` does.
- Expo ends steeply: a strip-high (15–22 px) move is within half a pixel of rest
  by ~70% of the duration. Large moves (an open child's height) still ease to the
  end.

## Gaps (DEC-223 candidates)

- `*frame-placements*`, a special variable reaching into evaluation. The fold
  state belongs in the plan inputs.
- A cell with an accordion is evaluated twice per manage (target and frame), and
  once per frame while a fold moves. Unmeasured.

## Deliberate edges

- Window children only; an accordion holding a container snaps.
- The pointer hits the frame plan mid-fold, as during a slide (DEC-332). Not
  checked for folds; inferred from `wm-tiers`.
- Popups escape the clip (river).
- An invalid `:duration` / `:easing` warns from inside evaluation, not from the
  WM as a strip's does.

## Reviewer's brief

Blast radius: `rule-placements` (a nil check per container when idle),
`arrange` (target tiers instead of frame tiers: same sizes unless a fold moves),
`render` (one more evaluation per changed target). Look at `advance-folds` and
`call-with-folds`.

## Outcome (2026-12-22)

Accepted by the user and live at 220 ms `:expo-in-out`. The code is kept. On main:
the tween, the evaluation hook, render, the `arrange` correction, the easing.

## Harvest

- IMP-103: prototype outcome and its gaps, appended to the card (one track).
- Memory: a script run from a jj workspace loads the main checkout's orrery unless
  it sets `CL_SOURCE_REGISTRY` as the justfile does.
- Slice left at `started`, as SL-043: closing it needs `/audit` → `/reconcile`.
