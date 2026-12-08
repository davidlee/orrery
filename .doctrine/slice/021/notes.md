# Notes SL-021: Nested tab bars give way without overlap; chrome property seed-independent

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Design review passes (2026-12-08)

- Pass 1, informal (pi, adversarial): overview and rule. Counterexample
  numbers corrected (seed 2, trial 919); seam-test redundancy and the
  `0 ≤ drop ≤ O` bound stated; a coordinate-frame objection was rejected with
  evidence and conceded.
- Pass 2, RV-095 (pi, adversarial): all five sections. F-1…F-7, all fix-now.
- **No further pass needed.** The rule has had two hostile passes and the
  remaining sections one; the last round's findings concerned evidence
  recipes, not the design. What another pass would probe, if wanted: whether
  the two exemplars stay on their shapes after `barred-plan`'s move (each
  asserts its shape, so a drift fails by name), and the reconcile wording for
  SL-005. Neither needs a pass before locking.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-08 · design locked (stage plan) · ec3e0bcf

### Produced

- DEC-224, DEC-225 (amended: seed 20260101), ASM-005; RV-095 (concluded);
  design.md (run dr-01a25550…, locked rev 54).

### Learned

- Lock gate refuses severe findings verified without a route; fix is
  reopen → dispose `--route` → verify → re-conclude. Set `--route` on the
  first dispose.
- research.md Thread 1's first reproduction was wrong (seed/rings); design
  cites seed 2 trial 919 (`research/raw/probe-sl021-review.lisp`).

### Open

- ASM-005 held: validated by pure test 2 / `*dropped-bar-tree*` exemplar.
- Reconcile: SL-005 design § "What is under a bar gives way" rewording
  (design § Code impact).
- Audit: re-run `research/raw/probe-sl021-sweep.lisp` and
  `probe-sl021-holes.lisp` against landed code (design § Verification).

## Bar-model dependency (2026-12-09, user's call: bar unit first)

The bar-per-child unit (IDE-021 v1, carded as IMP-116) runs **before** this
slice. It changes what a placed bar is made from: bars become plan output — a
band list per container entry, each band a rect, its owner entry and the
children it labels — instead of the single `container-entry-reserve` a
container has today.

What survives unchanged: this design's decision, "an item starts painting at the
lowest lower edge among the placed bars that hold it". It is stated over placed
bars, and a band still carries its owner, so "holds it" still reads. `bar-drop`
and the removal of `bar-seam` survive in shape.

What must be re-read when this slice resumes, and why:

- **`bar-lower-edge` inputs.** A placed bar's painted box still comes from
  `bar-box`, so the edge arithmetic stands; only the producer of the bar's rect
  changes.
- **The nested bar's first painted row** — the design says "its reserve top plus
  the gap's first share". There will be no reserve for a band; it becomes the
  band's rect top plus the share.
- **The plan illustration's numbers** (rows 64/67, the clamped reserve): a band
  carved before the leaf step gives the same rows for `tabbed`, so the shape is
  expected to hold, but the numbers are stated against a reserve and must be
  recomputed rather than assumed.
- **§ Code impact**'s file list: `ring-strips` and `giving-way-edge` change
  signature once (`bar` instead of `entry`+reserve), which the bar unit will
  have already done in `chrome.lisp`.

No phases exist yet (`plan` status), so the cost is a correction note at
reconcile, not a re-plan. Do not resume this slice before the bar unit lands —
re-baseline `research/` (`doctrine slice research 021`) at that point, since the
probes reach `chrome.lisp`.
