# Review RV-224 — plan of SL-036

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Review SL-036's implementation order against the locked design and the current
callers and test harnesses. Check that each phase can land green, that entry
criteria establish the required code, and that the restart cutover works with
the actual session loop. Check SL-037's shared drag and plan code at the phase
boundaries. Evidence comes from static reads of a shared checkout. Design
commitment coverage is reviewed in RV-223.

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->
