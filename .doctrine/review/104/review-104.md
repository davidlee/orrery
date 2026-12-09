# Review RV-104 — code-review of SL-023

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

**Subject.** The SL-023 prototype run in `.worktrees/shadow-proto`: the delta
`main..@` (8 commits) — the slice folder (scope, `design.md` D1-D9, `plan.md`,
`notes.md`), `src/model/chrome.lisp`, `t/chrome.lisp`, `t/fixtures/plans.lisp`,
`t/properties.lisp` — plus the `float-shadow` handle in the user's config
(`~/.config/orrery/init.lisp`, outside the repo). Read `PROTOTYPE.md` first: a
run ends in evidence, and the question this review answers is the user's — is
this a keeper, and if so does it promote in place or re-slice.

**Not in question.** The look. The user tuned it by eye in a nested river and
approved it (2026-12-09). Review the code that draws it, not the taste.

**Lines of attack.**

1. Geometry and correctness of the shadow strips in the pure model: a tile's
   strips cut to its own tile (D1) and by the bars (D6); floats; a plan showing
   a zoom (D5); hidden, zero-area and fullscreen windows; the layer nesting
   (D7); the throw (D8) and the cut by the border box (D9); degenerate boxes;
   hit state; the overlap oracle. Is every invariant the design states actually
   enforced, and does the code do what each decision says?
2. The tests: do they prove behaviour or shape (STD-002)? Are the fixtures
   shared the right way (STD-003)? Brittle, theatrical, or blind to the real
   risks? What breaks that no test would catch?
3. Design, scope and cohesion: does the code contradict a decision, the scope
   or the plan? Naming, duplication, dead code and coupling in
   `src/model/chrome.lisp`; the reaches a prototype is allowed but must record
   (DEC-223) — `orrery.model::*shadow-offset*`, the config handle, anything
   else — and what promotion must replace. Is the slice's own record honest:
   do the notes and the design describe what the code does?
4. Evidence: `just gate` and `just perturb` are claimed green on the last
   commit. Check the claim rather than trusting it.

**Invariants to hold it to.** POL-001 (zero warnings), POL-002 (perturbation
run green), STD-001 (tests supply the config they read), STD-002, STD-003,
ADR-002 (the WM thread owns state), ADR-003 (pure decisions below, thin
protocol appliers above), ADR-004 (geometry is derived into a published plan),
ADR-005 (one layout tree per cell).
