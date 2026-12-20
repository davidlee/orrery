# IMP-175: Camera follows the selection in selection mode: a run grown past the viewport's edge stays on screen

Asked for by the user, 2026-12-17, after SL-037's live check: "When selection
mode is active, camera should follow the selection anchor, not focus, otherwise
it can go off screen."

## Today

`show-camera` (`src/model/plan.lisp`) follows the recent tile of the focus
history and knows nothing of a seat's selection. In selection mode,
`extended-selection` (`src/model/selection.lisp`) moves the run's far end one
sibling at a time and leaves the focus where it was. So the run can grow past
the viewport's edge, out of sight, while the camera stays on the focused window.
(Read from the code, not reproduced.)

## Wanted

While the seat is selecting (`seat-selecting-p`), the camera keeps the moving
part of the selection in view.

## Open

- **Which item to follow.** The user said "anchor". In PRD-002 and the code the
  anchor is the fixed item a run starts from, and it always is or holds the
  focused window. The item that leaves the screen is the run's far end
  (`run-end`). Inferred: the user means the far end. Confirm before building.
- A selected container, or a run, wider than the viewport: `camera-following`
  would show its left edge.
- Leaving the mode: whether the camera returns to the focused window.
- How the selection reaches the camera step. It belongs to the seat, and
  `evaluate-cell` is given only the focus history; a change of selection alone
  must also bring a new plan. DEC-218 (the camera follows the focused tile)
  needs an amendment.
- One "what the camera follows" input would also serve IMP-163 (centring).

## Since IMP-163 (2026-12-21)

Supersedes "Today" above where they differ. `show-camera` now delegates to
`strip-camera` (`src/model/plan.lisp`), which picks what the camera shows from
the plan alone: the recent tile, its column (`column-index`), and the column
the focus came from (`came-from-column`), under the root's `:centre` and
`:centre-fitting`, which default to the style's `:strip-centre` and
`:strip-centre-fitting` (`run-params`; DEC-218 and DEC-221 amended). Following
the selection means giving `strip-camera` another "item to show" than the
recent tile. The selection is still not in the plan or `plan-inputs`.

New open points:

- Under `:always` or `:on-overflow`, whether the selection's far end is
  centred like a focused column, or only kept in view (edge-follow).
- `:centre-fitting` already shows a whole strip that fits, so the item only
  matters for a strip wider than the viewport.
- ISS-030 (a zero-width recent tile at the strip's far end) touches the same
  step.

## Settled with the user (2026-12-21)

- The camera follows the run's far end (`run-end`), not the anchor: the anchor
  is or holds the focus, so it is already shown.
- While selecting, the far end is edge-followed (`camera-following`) whatever
  `:centre` says, so the anchor stays in view as long as the run fits and the
  view does not jump on each step. `:centre-fitting` still centres a strip that
  fits.
- Leaving the mode, the normal rule resumes, so the camera returns to the focus.
- A far end wider than the viewport (a selection raised to the root, or a wide
  column) falls back to the normal rule.

## Sketch (agreed 2026-12-21)

1. `selection-far-end` (selection.lisp): `run-end` of `resolved-run`, pure.
2. `plan-inputs` gains `follow` (nil by default): the item the camera keeps in
   view in place of the recent tile. The plan records it (`plan-with` copies
   it), and `plan-current-p` compares it, so a change of selection alone makes
   a stored plan stale.
3. `evaluate-shown` → `show-camera` → `strip-camera` pass `follow`. In
   `strip-camera`, after the `:centre-fitting` test, a `follow` with a rect in
   the plan that fits the viewport is edge-followed; otherwise the rule is as
   before.
4. The WM's `plan-inputs` sets `follow` while `seat-selecting-p`, in the cell
   the selection is resolved in (`call-with-selection`).
5. `arrange` replans every shown cell each manage sequence; a selection command
   already brings one (the outline redraws). To be confirmed by an integration
   test.
6. Amend DEC-218; SPEC-002 if it states the camera rule.

Out of scope: ISS-030, IMP-207, and embeds where the stored tree differs from
the shown one (the far end is not found in the plan; the normal rule applies).

## Done (2026-12-21)

- `selection-far-end` (selection.lisp); `plan-item-rect`, the `follow` slot of
  `plan` and `plan-inputs`, and the new branch in `strip-camera` (plan.lisp);
  `selecting-far-end` (seat.lisp), read by the WM's `plan-inputs` (wm.lisp).
- A container is followed by its tile, not its window: the tab group of
  `*strip*` lands at 336, where its window c, inset 7, would land at 329.
- Tests: `t/plan.lisp` § Following the selection (six), `t/span.lisp` (the far
  end), `t/span-commands.lisp` (the input is set only while selecting).
- No integration test was added (STD-005). A binding's work is drained in the
  manage sequence, and `manage` then calls `arrange` with no condition
  (`src/wm/wm.lisp`), which replans every shown cell from `plan-inputs`. So a
  selection command brings a new plan, as any command does. A river test would
  show only that common path.
- DEC-218 amended; SPEC-002's `run-h` row notes the rule.

## Regression after promotion (2026-12-21)

The first promotion broke the live session: every manage sequence failed
`sendable-rect` (a tile at x -4148/5). Cause: a container's entry rect, like
a `run-h` column, has fractional edges (only leaf placements are rounded), and
`camera-following` keeps a fractional camera for a fractional rect. The unit
tests used `*strip*`, whose columns of 1/3 of 960 are whole. Fixed in
`strip-camera`'s `followed`, which now rounds the rect (`round-rect`); this also
covers IMP-163's `:on-overflow` pair. Test:
`show-camera-follows-a-fractional-rect-to-a-whole-pixel`. Promoted, and
restarted cleanly.

Checked live by the user, 2026-12-21: "it works". Resolved.
