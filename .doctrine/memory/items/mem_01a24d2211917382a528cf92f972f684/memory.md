The default-perturbation driver starts every row's children at once. In the
jailed workspace that 16-way load makes the pre-existing 1 s single-render
timing test `SWITCH-TIMING-IS-UNDER-THE-BOUND` (t/context-headless.lisp) miss at
30–40% of rows, while the same 16 rows at ≤4 concurrent are reliably green.

A red whole-set run is therefore not evidence of a regression. Re-run the
flagged rows serially (`sbcl --script scripts/perturb-defaults.lisp <row>`) and
treat the union of concurrent-pass and serial-pass rows as the evidence. SL-015
PHASE-03 and audit RV-069 used this; no attribute test ever failed.
