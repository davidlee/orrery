# Review RV-186 — code-review of SL-033

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Review SL-033 PHASE-01 through PHASE-05 at checkpoint 1 against the locked
design, the phase criteria and the binding commitment rows. Trace what two
published snapshots say, which facts the saver can skip, when River transfers
the keyboard, and how the queue and wire represent each case. Challenge the
tests with snapshot pairs, request shapes and interleavings they may miss.
Check the interfaces that delivery will call in PHASE-06 and PHASE-07.
