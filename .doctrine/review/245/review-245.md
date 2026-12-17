# Review RV-245 — code-review of SL-038

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Subject: SL-038's source delta, `f8051207..feb46c0e` over `src/` and `t/` (43 files,
+1949/-704), the diff at `.doctrine/state/rv-245/sl-038.diff`. Shape: `design.md`; rulings
R1-R7 in RFC-003's command targets; the six risk areas and the deliberate non-findings in
`notes.md` § Reviewer's brief. The question: keep the code in place, or re-slice.

Two independent pi threads, different briefs:

- **correctness** — the brief's six areas, worst first: the format 8→9 saved file and
  whether a damaged float costs more than itself; the two writers (`edit-floating`,
  `edit-holding-tree`) losing a box, mark or window, or a caller holding a container
  across an edit; `cell-holds-window-p` recursing in `manage` cleanup; plain floats on the
  picture path beside a floating container; commands reading `cell-tree` where the
  holding tree is meant; the `:grow` drag's `eq` liveness.
- **maintainability / DRY / architecture** — ADR-003 layering (pure decisions in
  `src/model`, thin appliers in `src/wm`), parallel implementations of float vs tile
  paths, function length and naming, cohesion of additions, tests stating behaviour
  (STD-002, STD-003, STD-005).

Each candidate is verified against the code before it is raised.

