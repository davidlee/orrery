# Scrolling, minimal: a root-only run-h rule and a focus-following camera

## Context

REQ-013 (scrolling layout) asks for columns on a horizontal strip that may be
wider than the output, with the focused column kept visible. DEC-217 settles
where scrolling lives: a rule allowed only at a cell's root, over a camera the
cell owns. river-window-management-v1 has no clip request, so only the output
edge can hide a window, and a nested scrolling container would draw over its
siblings.

This slice is the simplest cut that could work (IMP-101, agreed with the user
2026-12-07): `share-h` without the share, plus a camera that teleports to keep
the focused window on screen.

```
            canvas (as wide as the columns need)
  ┌──────────┬──────────┬──────────┬──────────┐
  │  col A   │  col B   │  col C   │  col D   │ ← new columns append here
  └──────────┴──────────┴──────────┴──────────┘
             ╔═════════════════════╗
             ║      viewport       ║  output size; camera = x offset (cell)
             ╚═════════════════════╝
```

## Scope & Objectives

1. **`run-h` rule.** Every child gets the same width, the root's `:width`
   param (a fraction of the viewport, default 1/2; DEC-221), and the full
   height. Offsets are a prefix sum; the leaf step adds gaps. Weights are
   ignored. A child may be a container and lays out
   inside its column as usual: not designed for, not designed out.
2. **Root only.** `(set-rule 'run-h :root)` makes a cell's root `run-h`; it
   is the explicit way in (REPL or init file). `run-h` is not in `*rules*`,
   so cycling the root rule moves away from it. A `root-only-p` trait, checked
   by `set-rule` and `group`, refuses it on a non-root container with a
   warning; `cycle-rule` skips it there (DEC-222).
3. **Camera.** An opaque value (today one integer x offset) owned by one
   module (DEC-218), held in cell state in memory only (DEC-220), recorded in
   the plan, moved by one pure step after evaluation, following the most
   recent tile (DEC-219), with margin `m` the root's `:margin` param
   (default 32 px; DEC-221):

   ```
   m'      = max(0, min(m, ⌊(vw − width)/2⌋))
   camera' = camera               the tile lies wholly within [vx, vx+vw] on screen
           = left  − (vx + m')    it lies off the left, or is wider than vw
           = right − (vx+vw − m') it lies off the right
   ```

   (`vx`, `vw`: the viewport's x and width; `left`, `right`, `width`: the
   tile's canvas edges and width.) Columns that fit never scroll; the margin
   applies only on landing (DEC-218, amended on RV-087 F-1). It teleports; no animation. A root whose rule is not
   root-only keeps the origin camera, so other layouts do not change.
4. **Navigation reaches off-screen columns** (REQ-013 criteria 1 and 2):
   the camera translates tiles, which preserves neighbour answers, so no
   neighbour code changes.
5. **New windows go at the end** of the strip: the context's new-window
   policy `:last` (DEC-097), configuration, no new code. An explicit split
   hint (DEC-025) still wins.
6. **Floats stay fixed to the viewport**; they do not scroll.
7. **Grow and shrink along the strip do nothing**: `run-move-edge` returns
   its own container (DEC-028).
8. **No style values and no perturbation rows** (DEC-221).
9. **The plan carries the camera** (it already records its area); tiles and
   container entries are translated in the plan, so render, chrome, hit-test
   and drag are unchanged.

## Non-Goals

- Width presets and per-column widths (REQ-013 criterion 3 stays open).
- Animation; mouse, wheel and gestures (IMP-064); centring; scrolling
  without moving focus.
- Stacking within a column as a scrolling notion; nested `run`; `run-v`;
  contexts side by side on one strip.
- IMP-052's on-screen / clipped / off-screen placement classes.

## Affected surface (coarse)

The design's § Code impact is the full list. In short:

- `src/model/camera.lisp` (new): the camera value and its functions.
- `src/model/builtin-rules.lisp`, `src/model/rule.lisp`,
  `src/model/resize.lisp`: the rule, its params and traits.
- `src/model/plan.lisp`, `src/model/drag.lisp`: the camera step, the plan's
  camera slot, `plan-current-p`.
- `src/wm/cell.lisp`, `src/wm/wm.lisp`, `src/wm/drag.lisp`: camera state and
  the plan input.
- `src/commands/commands.lisp`: the root-only refusal.
- `t/**`: tests; `gen-tree-literal :root-rule` in `t/properties.lisp`.

Neighbours, render and chrome do not change: they read the translated plan.

## Risks, assumptions, open questions

- **Assumption:** river places a window at negative or past-the-edge
  coordinates without complaint (IMP-052 cites `set_position`; SL-016's float
  overhang exercised it).
- **Settled in design inquiry:** the camera mechanism (DEC-218), what it
  follows (DEC-219), its lifetime (DEC-220), where width and margin live
  (DEC-221), the root-only guard (DEC-222), new windows via `:last`, the
  `run-h` traits, the test approach.
- **Assumption (ASM-004):** a single output. Plan rects are global, so with
  a second output beside the laid-out one, off-strip windows would be drawn
  there; IMP-102 carries the follow-up.
- **Confirmed in drafting:** an off-screen tab bar moves with its translated
  container entry; a switcher preview moves the camera like any focus
  change.
- **Known unguarded path:** ADR-005's output-loss graft (unbuilt) would nest
  a `run-h` root (DEC-220).

## Verification / closure intent

- Pure tests per module (rule, camera, plan, neighbour, commands, resize)
  and one property over `run-h`-rooted trees: after the camera step the
  recent tile lies within the margin (design inquiry inq-8).
- Default-perturbation run green (POL-002), zero warnings (POL-001).
- By hand on river: a root `run-h` with more columns than fit; focus walks
  off both edges and the strip follows.

## Follow-Ups

- Presets and per-column widths (REQ-013 criterion 3).
- Animation, wheel and gesture scrolling, centring.
- IMP-052's placement classes, if a reader appears.
