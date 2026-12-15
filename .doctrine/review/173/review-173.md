# Review RV-173 — design of SL-032

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Independent review of SL-032 revision 39. Trace the format and repair rules
through decode, build, install and publish. Replay the close/fallback case
against saved history, and test whether the headless oracle distinguishes
restored focus from River retaining its previous focus. Check the draft's
governance and code-impact claims against those paths.
