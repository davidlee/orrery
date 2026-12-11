# Review RV-121 — code-review of IMP-141

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

## Synthesis

- **Overall**: acceptable
- **Synopsis**: The commands met the sketch on ordinary rows and columns. They
  failed where one child stands for several: hidden tabs and master-stack
  columns. Both came from treating a run as one container and had no test. The
  eight findings are fixed in 3dac3b11, with the user's rulings on weight, grouping
  and how a run travels. The fixes were checked by the agent that wrote them.
- **Haiku**: Two windows as one / the columns counted wrongly / now they keep their place
