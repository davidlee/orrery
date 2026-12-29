# DEC-185: Floats may overhang the area down to a minimum visible margin, enforced at placement; placement classes are derived from rect and plan area

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Note, 2026-12-07 (SL-016 reconcile, RV-075)

Refined in drafting and review (SL-016 design.md): the margin is measured on the placement rect; placement classes are withdrawn (DEC-192).


## Amendment, 2026-12-29 (IMP-091): a drag stores the clamped box

The consequence left open above, whether a drag stores the clamped box, is settled by what
the code does; nothing was changed. A move drag stores the box as clamped: each frame,
`write-carried-box` (`src/wm/drag.lisp`) writes what `moved-box` (`src/model/plan.lisp`)
answers, which is the moved tile after `clamped-tile`, read back as a box. So a move that the
clamp held back leaves the stored box where the float was shown. A motion of nothing leaves
the box as it was, neither rounded nor clamped. The move keys use `moved-box` too
(`nudged-box`).

"The stored box is not rewritten" in the choice still holds for display: `floating-tile`
clamps what it shows and writes nothing, so a change of area rewrites no box.
