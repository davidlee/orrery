# Review RV-040 — design of SL-010

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Review revision 43 of the SL-010 design against DEC-091 through DEC-104,
PRD-001, SPEC-001, and the current WM and River protocol paths. Trace retained
context and window arguments across removal and reap. Check context order,
per-seat focus, and shared-window chrome across a switch. Read the stepped-WM
and headless verification proposals for what their observations can establish.
