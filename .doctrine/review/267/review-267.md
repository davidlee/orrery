# Review RV-267 — code-review of CHR-047

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

## Synthesis

**Overall**: acceptable.

**Synopsis**: the prototype cards left sound code with one weak seam: a feature
written for a cell's own tree, then met by an embed (SL-043). The three defects
(F-1 to F-3) were all there, and none had a test. They are mended in `bdb12823`
with tests that failed first, and the small duplicates (F-5) in `724f90d2`.
The gate and the integration suite pass on `724f90d2`; `just perturb` was not run.

Two larger refactorings are filed: a record for a plan's inputs (CHR-048) and the
split of `context.lisp` (CHR-049).

Standing, from reading and not probed: a command that moves a *container* out of an
embed (`move-to-context`, `carry-to-*-context`) still takes the whole container, with
any window in it that the embed hides because the host tiles it. The container moves
as one item, so this was not raised as part of F-1.

**Haiku**:
A leaf shows a house;
the window you cannot see
no longer closes.
