# Review RV-026 — reconciliation of SL-005

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Mode: conformance (self-audit; one agent drives raiser and responder).

Surface reviewed: SL-005's tip `9f7eb4f8` (all twelve phases landed, plus the
RV-017 F-3 verification), checked out as the jj workspace `sl005-audit`
(`../orrery-sl005-audit`), because SL-006 is executing in the main tree. Not a
dispatched slice: no candidate branch. Ledger writes from the main tree
(`.doctrine/` only).

Lines of attack:

1. Mechanical conformance: `doctrine slice conformance 5` (41 conformant,
   0 undelivered, 76 undeclared). Every undeclared path dispositioned.
2. Gates at the tip: `just gate`, `just integration`, `just
   style-independence`, `doctrine slice verify-vt 5`, `doctrine check gate`.
3. Instrument-routed design findings: RV-017 F-3 (control) re-run by the
   raiser at `b7a0ed5`.
4. Items the run deferred to audit (notes § Autonomy log, "flag for audit" /
   "deferred (audit)"): ISS-006, PHASE-06 review F-8, design-wording flags
   (PHASE-05 D2, PHASE-06 worked example, PHASE-07 cost-table row 6,
   PHASE-10 live-table writers, PHASE-12 "record last"), PHASE-09 set-style
   duplication, CHR-012 drive-bys.
5. Reconcile owes recorded during design: REQ-025 criterion 3, ADR-004
   §2/§6, CPT-004, PRD-001 §2, dated/terminology notes on decisions.
6. Ledger hygiene: RV-020 (terminology-round design pass, waived) still
   reads active.

Invariants held: design § Verification's criteria; POL-001 (zero
warnings); ADR-003 (pure decisions below, thin appliers above); C-244 (the
five unchanged files untouched by SL-005).

## Synthesis

**Closure story.** SL-005 (style, tab bars and window chrome) landed in
twelve phases. At its tip (`9f7eb4f8`) every gate is green in an isolated
workspace: unit 2884/0 with lint 0 warnings, integration 288/0,
style-independence "both suites passed", `slice verify-vt` 32 PASS,
`doctrine check gate` exit 0. VH-1 passed (the user, 2026-12-05). The
design-review control RV-017 F-3 (`sync_next_commit` ordering) was re-run
by the raiser on the finished tree. With `emit-buffer` sending no sync, the
headless test fails 2 of 19 checks. Restored, it passes 19/19. Conformance
reads 41 conformant and 0 undelivered. Of the 76 undeclared paths, one is a
real missing selector (F-2) and the rest are foreign or SL-005's own notes
(F-3). The headless test confirmed the design's three open inferences:
river releases a replaced buffer, a null attach unmaps a decoration, and
destroying decorations before the window is accepted. The five files that
had to stay unchanged (C-244) were not touched by SL-005's commits.

**Findings.** One code defect remains: ISS-006 (F-1). A bar overlaps a
descendant whose top lies inside its outer band. It needs a tile under the
band's height under a reserve, so it is reachable only through literals or
tiny areas. It is fixed in this slice: giving way is widened to the band
(the user's ruling). The rest is text: one missing selector (F-2), five
loose design passages (F-4), one silent case (F-5), and the governance
revision that DEC-049 deferred to reconciliation (F-7). One duplication
(F-6) waits on IMP-017, because its fix lies in a file this slice could not
touch.

**Standing risks** (already backlogged, not raised again): RSK-006 (a
second fault during chrome cleanup can strand objects); IMP-040 (render's
chrome steps other than the operations are not contained); IMP-043 (lint
drops orrery's own redefinition warnings, which let a test pass by
accident until `9f2e8d42`); IMP-037 (painter follow-up from PHASE-08).
DEC-046, DEC-050 and DEC-051 remain accepted risks (client-side-only
decorations, oversize windows, an absent chrome item after a fault in an
idle session). Output scale is not handled. `release-global`'s two
teardown branches (release vs client-side destroy, by bound version) are
both coded, but which one river's versions take was not observed.

**Tradeoffs accepted.** Foreign paths in the recorded ranges are tolerated
rather than re-recorded (F-3). CHR-012 (SL-004's code-review refactor) was
offered as drive-bys; SL-005 took none, so CHR-012 is unchanged.

## Reconciliation Brief

### Per-slice (direct edit)

- **F-1** — design.md § Desired chrome → "What is under a bar gives way":
  a descendant gives way when its top lies in `[seam, seam + O)`, not only
  on the seam. A window clips its top outer rings to the bar's lower edge.
  A descendant bar starts no higher than `seam + O`. Write it once the fix
  lands; cite ISS-006.
- **F-2** — selector registry (load-bearing): `doctrine slice selector add
  5 justfile` with intent `design-target`. Mirror it in design.md's
  target list.
- **F-4** — design.md:
  (a) § Desired chrome (ring strips): a ring crossing the top and bottom
  strips is a run plus two corner legs (up to three fills), per DEC-038.
  It is not one fill per ring.
  (b) The worked example's "a's left outer ring runs from y = 28": name the
  left strip, and say that a's top strip paints the outer leg on row 27.
  (c) The cost table's row 6: a tabbed container appearing first also moves
  or redraws the wrapped window's strips, as in row 5.
  (d) § Drawing: the live table's writers are `apply-chrome`'s operations
  (through `record-chrome` and `unmap-chrome`), `destroy-window-chrome`
  and `destroy-all-chrome`.
  (e) The "record last" passage (C-161): the chrome-surface carries its
  item from creation. Only `record-chrome` claims it in the live table,
  after the commit.
- **F-5** — design.md § Desired chrome: with a zero-width first ring,
  nothing separates a bar from the window under it.

### Governance/spec (REV)

- **F-7** — one revision, per design § Governance (DEC-049):
  - ADR-004 §2: a rule may declare a `reserve` trait; add a `tabbed` row;
    the evaluator takes a style and insets leaves; the `overlay` row is
    unchanged.
  - ADR-004 §6 and CPT-004: the plan is a struct of window entries,
    container entries and the style. Write against SL-004's REV-004 text.
  - REQ-025 criterion 3: a single-window `overlay` may stay without a
    visible sign; a `tabbed` container shows its one-tab bar.
  - PRD-001 §2: the tab bar belongs to `tabbed`; `overlay` has none
    (DEC-039).
  - Terminology notes on DEC-035, DEC-036 and DEC-041: frame, strip and
    anchor become the rev-61 terms (container entry, reserve, origin).

## Reconciliation Outcome

### Code landed
- ISS-006 fix `01d16a58` (change `kypvumxw`) inserted between `9f7eb4f8`
  and SL-006's first commit (user's choice, 2026-12-05); 11 descendants
  rebased without conflict. Combined tip (SL-006 PHASE-02) green in the
  `sl005-audit` workspace: unit 3004/0, lint 0 warnings, integration
  288/0, style-independence passed. ISS-006 → resolved (fixed); workspace
  `sl005-audit` forgotten (F-1).

### Direct edits applied (user agreed 2026-12-05)
- design.md § Desired chrome → "What is under a bar gives way": seam and
  lower edge named; giving way over `[seam, seam + O)` (F-1, ISS-006).
- Same paragraph: a zero-width inner ring separates nothing (F-5).
- design.md § Ring strips, Picture: corner legs, up to three fills (F-4a).
- Worked example: `a`'s top strip paints the leg on row 27 (F-4b).
- Reconcile cost table, row 6: strip draws or moves as in row 5 (F-4c).
- Overview "applier → live", § Applying operations and § Code impact:
  writers through `record-chrome` and `unmap-chrome`; the surface holds its
  item from creation, only `record-chrome` claims it (F-4d, F-4e).
- Selector `justfile` (design-target) added; § Code impact row (F-2).
  Conformance: 42 conformant, 0 undelivered.

### REVs completed
- REV-005 (`reconcile-sl-005`): done — ADR-004 §2 and §6, REQ-025
  criterion 3, PRD-001 §2 (F-7). Knowledge records under the same
  agreement: CPT-004 body; dated notes on DEC-035, DEC-036, DEC-041.
  Rationale in revision-005.md.

### Withdrawn / tolerated
- F-3: foreign paths in recorded ranges tolerated (finding disposition).
- F-6: duplication waits on IMP-017.
- F-8: fixed during audit — RV-020 concluded as waived (no reconcile write).

Reconcile pass complete — handoff to /close.
