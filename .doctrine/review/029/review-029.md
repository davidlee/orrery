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

## Synthesis

**Overall**: acceptable.

**Synopsis.** The SL-005, SL-006 and IMP-039 code holds its architecture: chrome
decisions are pure in src/model, the appliers are thin, and the pi passes found
no functional defect in ring and bar geometry or the applier's failure paths.
The findings repeat RV-022's pattern in the tests. Defaults leak into tests
(F-1 the minimum share; F-2 the harness-wide zero style; F-3 a self-checking
copy of the shipped keymap). Fixtures spread by load order and in parallel
(F-4, F-5). Some assertions pin internal shape (F-6). In src, the chrome
surface and key vocabulary are owned loosely (F-7, F-8), with small facade and
commands tidies (F-9..F-11). F-1..F-11 fold into SL-007's themes 1, 3 and 6;
F-12 (duplicate per-seat ensure step) goes to CHR-014.

Accepted without a finding: DEC-061's single code-not-config test; the
zero-style corpus as a recorded snapshot whose recorder lives in
.doctrine/state/slice/005; run-suite's global *style* as a mechanism (F-2
asks only that tests depend on it explicitly).

**Haiku**:
Borders drawn in clean,
yet the tests still lean on what
the defaults once said.
