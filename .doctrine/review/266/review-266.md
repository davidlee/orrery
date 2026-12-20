# Review RV-266 — reconciliation of SL-040

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Mode: conformance, self-audit. Surface: `main` in the primary checkout, the slice's
commits 153e95f5..65046e80 as they stand after IMP-187.

Lines of attack:

- The hint is the outcome: no drop lands where no hint showed, and every case the
  design says drops, does (DEC-128, DEC-372, DEC-387).
- What is under the pointer: the topmost drawn surface, floats included.
- The grab guards, and what `click-focus` changes after them (left by PHASE-08).
- Seat state: chrome press, buttons and seeded modifiers never outlive their use.
- Tests: each case the design's verification list and the VT rows name; STD-001.
- Paths touched against paths declared.

Inputs: my reading of the source diff, probes, and two read-only pi reviews (source;
tests). Findings say which they come from.
