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
