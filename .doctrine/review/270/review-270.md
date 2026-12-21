# Review RV-270 — design of SL-045

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Review Section 1 of SL-045 at design run revision 27, section fingerprint
`53cb091201b0`. Check the whole-entry primitive against the existing
one-window contract, DEC-216 arrival history, DEC-399 overlap restoration,
and the model operations it proposes to reuse. Use concrete move cases to
check the ordering of validation, history writes, and source departure.
