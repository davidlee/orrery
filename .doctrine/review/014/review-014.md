# Review RV-014 — design of SL-004

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Codex reviewed the materialised SL-004 design at revision 54. The pass
checks handler answers against the accepted decisions, replays nested edits
with unequal weights and two seats, and checks whether the proposed tests
would reject concrete faults. It also checks the command entry points,
current rule extension surface, binding table and design-target selectors.
The draft and existing source are the evidence. SL-004 behavior remains to
be exercised during implementation.

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->
