# IMP-043: Lint should fail on redefinitions of orrery's own functions, at least across test files

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`scripts/lint.lisp` drops `sb-kernel:redefinition-warning` (RV-019 F-1),
which hides the protocol package's own redefinitions but also hides
orrery's. All test files share one package, `orrery/tests`, so a
same-named helper in a later-loaded file silently replaces an earlier
one.

Evidence from SL-005:
- PHASE-12: `live-chrome` was defined in both `t/chrome-applier.lisp` and
  `t/chrome-headless.lisp`. A worker caught it by reading.
- PHASE-11: `error-text` in `t/cell.lisp` replaced the applier's helper.
  The applier's `only-error-p` check passed by accident on a printed
  "not a function" error. Fixed in 9f2e8d42.
- Friction observation 01a24182 (b02ccccf).

Proposal: keep dropping redefinitions whose source is outside orrery, and
count those inside orrery's own systems (`orrery`, `orrery/tests`) as
warnings. POL-001 (zero warnings) then covers them.
