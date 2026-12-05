# Review RV-029 — code-review of SL-007

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Subject: the src/ and t/ change since RV-022's baseline, 591c9de0..bca197df
(about 10k lines: SL-005 chrome, SL-006 modes and keymaps, IMP-039 layer
shell, smaller fixes). Targeted at SL-007 because SL-007 is where in-theme
findings get fixed; out-of-theme findings go to the backlog. SL-005 and SL-006
had reconciliation audits (RV-026, RV-028), which check conformance to design,
not design quality. Depth: full, as a pre-design input to SL-007.

Lines of attack (the RV-022 dimensions):
- Test independence: no test depends on shipped defaults (keymaps, *rules*,
  defparameter values, default style). User rule, IMP-036.
- Fixtures and helpers: one helper per idea, shared in t/fixtures.lisp, not
  reached across files by load order; no parallel helpers.
- Tests pin behaviour, not handler names, table sizes or internal steps;
  properties drive real code and fail loudly.
- Module shape and cohesion: one concept per file; vocabulary owned once.
- Naming: one meaning per name.
- Layering: ADR-002 (WM thread owns state), ADR-003 (pure decisions below,
  thin appliers above), ADR-004 (stored tree, derived plan).
- DRY: parallel implementations, repeated patterns.
- POL-001: zero warnings.

Method: four pi first-pass reviews by area (chrome; modes and keymaps; seats,
layer shell, session and river; cross-cutting tests). Every candidate is
re-read against the code before it is raised.
