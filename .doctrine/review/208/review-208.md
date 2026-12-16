# Review RV-208 — code-review of IMP-168

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

- adjudicate the DEC-311 gate removal and `climb-answer-if` fold against
  DEC-323, DEC-308/309/123/120/125
- check handlers and units: `run-move-edge` against `owner-extent` for the
  `run-h` root; split precedence; corner replay
- probe the newly reachable drag-session paths: liveness premises (camera,
  focus history, floats) against strip camera-follow
- judge the rewired tests (behaviour vs shape, lost DEC-311 coverage) and the
  docs/spec reconciliation
