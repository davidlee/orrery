# Review RV-103 — reconciliation of SL-021

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Conformance audit of the SL-021 implementation in the primary jj workspace.
The code commits are `8e67205f` (PHASE-01) and `b6d4cca0` (PHASE-02).
Check DEC-224 against the rule, placed boxes and both pure tests. Check
DEC-225 against the shared oracle, exemplar reach and restored seed. Re-run
the sweep and uncovered-row probes, the gate and default perturbation.
Compare the recorded phase boundaries with the code imports, and trace the
plan variance and SL-005 prose obligation into the handoff.

## Synthesis

DEC-224 uses the boxes that chrome actually placed. A nested bar starts at
the lowest lower edge of the enclosing bars that reach below its first row.
The same predicate clips the window ring against all placed bars. The
dropped-bar exemplar checks the cut at row 28
and calls the same fill oracle as the property. The second pure test checks
that the bars and ring cover the intervening rows. Both callers use the
three-argument predicate; bar placement still needs the style's gap share.

DEC-225 restores seed 20260101 and counts the two exemplars alongside the
existing random trials. Those counters show that the checked plans reached
the shapes. The random sweep reports generator reach independently. It
missed the inside-band shape at 300 trials on six seeds, including 20260101.
The phase's negative control without the exemplars reproduced the guard
failure on that seed. Audit also loaded the PHASE-01 property, which uses
only random trials, with seed 20260101 and saw the same inside-band guard
fail. The audit replay found zero overlaps and zero
unpainted rows on seeds 20260101, 20260102, 1–7 and 99 at 1000 trials each.
All 30 seed lines from the two probes matched the phase evidence.

The phase patches touch the four declared files. Correcting the source
delta records removed the false path drift. The audit records EX-2's
signature wording as a realisation variance and carries the SL-005
paragraph to reconcile. Level-skipped and fully clamped bars remain
outside the fixed exemplars, as accepted in the design.

The gate passed 9608 checks with zero lint warnings. Default perturbation passed
with 9608 unit and 1072 integration checks after putting headless river
in a private runtime directory. Perturbed unit and integration wall times
were 5.5 s and 82.6 s, above their printed budgets. The phase diff adds no
random trials. For a same-environment PHASE-02 comparison, reloading the
PHASE-01 property file with its committed seed gave 5.4 s and 5.5 s in
alternation with the current property, which gave 5.4 s and 5.5 s.

## Reconciliation Brief

### Per-slice (direct edit)

- **F-3 · SL-005 `design.md`, “What is under a bar gives way”.** State
  DEC-224 over placed boxes. A descendant window or nested bar starts at
  the lowest lower edge of the bars that hold it and reach below its first
  painted row. Use the placed edge of a dropped bar and explain the coverage
  of the rows removed by the cut (ASM-005). Keep the seam as the location of
  DEC-040's separator and preserve the text from “With a zero-width inner
  ring” onward, as specified by SL-021.

### Audit repairs already applied

- **F-1.** Re-recorded the two source deltas by import commit. Conformance
  now finds four declared paths, no undeclared paths and no undelivered paths.
- **F-2.** Appended a realisation variance for C-02 in the commitment
  ledger. The issued plan and the accepted give-way rule are preserved.

## Reconciliation Outcome

- **F-3.** Rewrote “What is under a bar gives way” in SL-005 `design.md`
  to match DEC-224. The paragraph uses placed boxes, includes nested and
  dropped bars, and credits their coverage of the cut rows to ASM-005.
  It retains DEC-040's separator and the text from “With a zero-width
  inner ring” onward.
- **F-1 and F-2.** Read back the corrected phase ranges and the C-02
  realisation variance. Conformance matches all four design targets.
