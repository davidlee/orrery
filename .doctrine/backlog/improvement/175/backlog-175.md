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
