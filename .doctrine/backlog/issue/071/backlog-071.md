# ISS-071: Selection outlines of a tier below a fullscreen pin are raised above it

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Split out of IMP-128 on 2026-12-23, when the rest of IMP-128 was resolved.
First raised as RV-147 F-7 (SL-029's audit).

## The defect

`raise-operations` (`src/model/chrome.lisp`) raises each tier's stack, bottom
to top, and then raises the interaction outlines once, above every tier. The
outlines come from every drawn tier. `drawn-tiers` (`src/model/display.lisp`)
keeps the tiers up to and including the first fullscreen one, so a tier
*below* a fullscreen pin is still drawn.

Case: a pinned window is fullscreen. The keyboard is in the base tier, with a
live selection. The base tier's selection outline is raised above the
fullscreen pin and shows over it.

This contradicts SL-029 design.md ("a tier above one whose plan shows a
fullscreen window draws no chrome"), read with the intent that nothing is drawn
over a fullscreen window.

Evidence: read from the code on 2026-12-23. Not reproduced live.

Swap outlines cannot reach this: no drag starts while a shown cell is
fullscreen.

## Options

1. Raise the outlines no higher than the first fullscreen tier.
2. Draw no interaction outlines while a fullscreen window is shown.

Option 1 keeps a fullscreen base tier's own outlines; option 2 is simpler.
Test as a pure function over `raise-operations` (see `t/chrome.lisp`, the
`raised` helper around line 3036).
