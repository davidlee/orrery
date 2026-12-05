# Review RV-034 — design of SL-009

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Codex reviewed all eight sections of SL-009 at revision 34 against the
accepted ID decisions, ADR-002 through ADR-005, SPEC-002, and the SL-007
and SL-008 tree and chrome contracts. The review traces both cell entry
points, window announcement, preservation through normalisation, and the
path from stamped tree to live chrome. It also checks whether the proposed
tests would distinguish stable IDs from ordinal reuse.

An isolated SBCL probe used the draft stamping and minter logic with the
current layout and reconciliation functions. It reproduced duplicate bar
keys from same-minter container versions, surface replacement on a focus
switch, removal at zero width, and the change in holder ID when a rule edit
collapses a container.
