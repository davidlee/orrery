# Review RV-244 — code-review of IMP-094

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

The code of two items: IMP-094 (`739f7952`, a box per float) and IMP-180 (`ebc45714`, the
plan holds the floating list, not pairs of child and box). Lines of attack:

- Every way an entry goes must remember its box, and no float may be without one.
- A box must not leak between cells, or onto a tile.
- A plan must go stale on exactly the changes it did before IMP-180.
- The saved form: what it refuses, and both kinds of box through a restart.
- Tests that lost their force when the box moved off the window.

## Synthesis

**Overall:** solid

**Synopsis:** No defect of behaviour found. `edit-floating` is the one writer of the floating
list and the one place that remembers a box, so tiling, detaching, moving and removing a
context all go through it. `float-window` and `add-floating` refuse a missing box. IMP-180's
argument holds: children are read-only and `child-with` answers the same object for an equal
box, so comparing children by EQ decides what the box comparison did. `with-entry` and
`floating-window-box` each replaced a duplicate.

Two nits, both fixed: comments that named the old model, and two assertions that could no
longer fail.

Accepted, as ruled: a window's first float in a second context lifts in place while its only
other float is still up, since no float of it has gone yet.

Run on 2026-12-18, at `8809dfed`: gate, integration (190 tests) and `just perturb` pass. The
gate passes again with the fixes; the other two were not run again, as the fixes touch
comments and two unit assertions.

**Haiku:**

The box finds its float;
the window, letting it go,
remembers the place.
