# Review RV-269 — reconciliation of SL-044

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Conformance audit of SL-044 (single phase, in-tree, primary checkout; commits
ec35f406 feat, 0843d9ea refactor). Subject: design.md sec-1..sec-5 (locked
after RV-268), DEC-392, plan.toml PHASE-01.

Lines of attack:

- Behaviour (sec-1, sec-4): each worked row of sec-4 present in
  t/direction.lisp and green; the flip; the overlay rename with unchanged
  expectations; RV-268 F-2 container-tab row.
- Mechanism (sec-2, sec-3): `+tab-bar-axis+` text and placement; exactly two
  readers (tabbed handlers, reach-step); no handler tests a side; `rule-axis` of
  tabbed still nil; `default-step`/`side-direction`/`default-beside` unchanged;
  nothing exported.
- Scope (sec-5): only the five declared files; `orrery.asd`,
  `src/packages.lisp`, `src/commands/`, `src/wm/` untouched
  (`slice conformance`).
- Gates: `just gate`, integration, perturb (POL-001, POL-002);
  `doctrine check gate`; `verify-vt`.
- Records owed (design § Records and follow-ups): SPEC-002 text, DEC-039,
  DEC-024, ISS-036, IMP-162, IMP-032 — confirmed still unwritten, routed to the
  reconciliation brief.
- Config retirement (EX-5): prototype gone, file compiles.


## Synthesis

SL-044 delivers design sec-1..sec-5 as written. `tabbed` now steps along its
tab bar and is nil across it, so Up and Down leave the tabs through the climb or
the root wrap. Entry from the side lands at the near end of the bar; entry from
above or below lands after the recent tab. Both handlers are the default
handlers applied along `+tab-bar-axis+`: `entry-along` is shared with
`default-entry`, and `tabbed-step` is `step-toward` along the bar. No handler
tests a side. The constant has exactly the two readers DEC-392 names (tabbed's
handlers and `reach-step`). `rule-axis` of tabbed stays nil, so placement,
beside, move-edge and the wrap are unchanged.

Evidence:

- `slice conformance`: 5 conformant, 0 undeclared, 0 undelivered.
- `verify-vt`: VT-1..3 PASS.
- `just gate`: 26170 checks, 0 failed, lint 0.
- After the refactor, `doctrine check gate`: 26172 checks, 0 failed, lint 0.
  The rising count comes from concurrent CHR-050 work in the shared working
  copy.
- Integration: 196 tests, 1318 checks, 0 failed.
- Perturb: all pass.

Red ran first and failed exactly the rows the plan predicted. No test outside
`t/direction.lisp` changed, so the risk the plan named did not materialise. The
config prototype is retired, and `join.lisp` compiles clean.

Standing risks: none in code. Users who relied on Up/Down walking tab order
lose that; DEC-392 rules this deliberately, and tab stepping stays a separate
action. ISS-060 (accordion slot vs enter) stays outside this slice.

Accepted tradeoff: F-4. A post-phase refactor sits outside the recorded
delta because a jj range cannot exclude the doctrine-only commit between them.

## Reconciliation Brief

### Per-slice (direct edit)
- None. design.md sec-3's placement note is already true after 0843d9ea
  (F-3, aligned).

### Governance/spec (REV)
- SPEC-002 § Rule traits and handlers (F-1): replace "Without an axis, the
  step handler uses child order…" with "the default step handler…", followed
  by tabbed's handlers as the exception (step and entry along the tab bar,
  DEC-392). In the `tabbed` row, name `tabbed-step` and `tabbed-entry`; its axis
  cell stays "No axis, keeps one child". → REV modify.
- SPEC-002 § Directional movement (F-1): add the bar-axis paragraph. Inside
  tabs, a move follows the bar (Left/Right along it and out at its ends;
  Up/Down leave above or below). Entry from the side lands at the near end, and
  from above or below after the recent tab. A step onto a container tab enters
  it. `+tab-bar-axis+` is read only by tabbed's handlers and `reach-step`, and
  `rule-axis` stays nil. → same REV.

### Governance records (notes; knowledge / backlog edit)
- DEC-039 (F-2): amendment note. Tabbed's traits are overlay's plus
  `:reserve`, `:step` and `:entry`. It no longer keeps overlay's default
  direction handlers, and stepping between tabs stays a separate action
  (DEC-392).
- DEC-024 (F-2): dated note. Its built-in answers for "overlay, and any rule
  with neither axis nor handler" no longer cover tabbed; DEC-392 gives
  tabbed's answers.
- ISS-036 (F-2): dated note. DEC-392 supersedes its statements that tabbed
  walks tab order on every side, and its constraint "No non-accordion movement
  may change" as it bears on tabbed.
- IMP-162 (F-2): note. `+tab-bar-axis+` does not make tabbed an axis rule, and
  the `cross-rule` sketch reads `rule-axis` (DEC-392). The join.lisp tabbed
  prototype is retired (SL-044).
- IMP-032 (F-2): note. DEC-392 supersedes "stay the same for `tabbed` as for
  `overlay` (DEC-039)"; tab stepping stays a separate action.
- ADR-004 §2: no change. It states the default handlers, and `accordion-step`
  is the precedent.

## Reconciliation Outcome

### Direct edits applied
- None. The brief listed no per-slice edits; F-3 was aligned.

### REVs completed
- REV-049 (`reconcile-sl-044`): done. One `modify SPEC-002` row, landed by
  hand. Its three edits: § Rule traits and handlers (the default step handler
  paragraph, with tabbed's handlers as the exception); the `tabbed` row's
  placement cell (axis cell unchanged); and the § Tree edits **Directional
  movement** paragraph on the bar axis. Covers F-1. Before/after text is in
  revision-049.md.

### Record notes (F-2)
- DEC-039: amendment appended (traits, separate tab stepping).
- DEC-024: dated note appended (tabbed is no longer under its no-axis answers).
- ISS-036: dated note (its tabbed statements and the non-accordion constraint
  are superseded for tabbed).
- IMP-162: note (the tabbed part is promoted, `cross-rule` reads `rule-axis`,
  D2 stays open).
- IMP-032: note (DEC-039 sentence superseded; the commands are still wanted).
- ADR-004 §2: unchanged, as the design states.

### Withdrawn / tolerated
- F-4: tolerated. The post-phase refactor lies outside the recorded delta; the
  rationale is in the finding's disposition.

Reconcile pass complete: handoff to /close.
