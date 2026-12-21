# Review RV-272 — design of SL-046

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Review the SL-046 design as each draft section arrives, against the accepted
behaviour table in DEC-413, the underlying decisions, and current model and
command entry points. For section 1, check that shared travel preserves the
step, climb, wrap and stop contracts, and that the neighbour dispatch covers
both built-in and configurable layout rules. Later sections will be checked
for placement, weights, slot preservation, selection, and column creation.
