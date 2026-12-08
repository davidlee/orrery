# Review RV-092 — reconciliation of SL-019

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Mode: **conformance**. Surface: `main` at `4efb24cd` (SL-019's six phases,
rebased, plus the SL-020 merge fix-up), in the primary tree. Not a dispatched
slice.

Lines of attack:

1. **Gates on the landed tip.** Unit 9412/0, lint 0, perturb 19/19 on
   `4efb24cd` (run 2026-12-08). The SL-020 merge commit is post-phase code: does
   it stay inside the design?
2. **Path conformance.** `slice conformance`: 6 undeclared, 1 undelivered.
   Each is a lead, not a finding.
3. **Design vs code, section by section** (Rule-owned params, column model,
   handlers, commands and policy): signatures, placement, invariants.
4. **The deviations the implementing session logged** (placement moved for
   build order; EQUAL not EQ in `container-with-rule-params`; `move-divider`
   signature; delta command parameter type; `selection-in-tree`'s identity
   answer; checks beyond plan; record-delta ordering; re-recorded change sets).
5. **Verification integrity.** The property seed changed 20260101 →
   20260102 in PHASE-06 to get past a pre-existing failure. The user ruled
   that a bad-reason change (2026-12-08): it is a finding, not an accepted
   change. Diagnosis in ISS-024.
6. **Commitment ledger** quotes and variances.

## Synthesis

**Closure story.** SL-019 delivers what its design commits to. Two read-only
section-by-section checks (pi, thread A: rule-owned params and the column
model; thread B: handlers, commands and the new-window policy) found every
function, type, test and binding the design names. No design claim is missing
from the code. The gate on the landed tip `4efb24cd` is green: unit 9412/0,
lint 0, perturb 19/19; `slice verify-vt` passes every VT criterion. The SL-020
merge fix-up stays inside the design: run-h's margin and SL-020's command
tests now read through `rule-params`, which is the design's own rule.

**What the audit changed.** F-9 only: the phase change sets named workspace
commits that the rebase left off `main`. They now name `main`'s commits, and
the merge fix-up rides with PHASE-05.

**Where the design is wrong (F-2..F-8, F-10, F-11).** All of these are
design-wrong, and the code is the truth in each. The text placed code where
build order forbids it (F-5) and said EQ where RV-090 F-3 showed EQUAL is
needed (F-4). It missed paths and signatures (F-2, F-3, F-6) and contradicts
itself over empty containers (F-7). Its caller lists are stale (F-8). It also
leaves out a no-op rule (F-10) and two edge cases (F-11). None changes
behaviour; all go to reconcile as per-slice edits plus selector changes.

**Standing risk.** F-1: `*property-seed*` stays at 20260102, chosen because it
passes. Behind it is a real, pre-existing defect: a nested tab bar that drops
to its parent bar's edge overlaps a window's top ring (`giving-way-edge`).
The reach guards of `chrome-fills-do-not-overlap` also pass at only 3 of 10
seeds. Both are owned by ISS-024, which is to be sliced; that slice puts the
old seed back.

**Accepted tradeoffs.** Checks beyond the plan (the hop checker rejects a hop
that moves the master or another window's column; the mirror property checks
an involution) strengthen the evidence and need no change. The master-step
guard (RV-090 F-2) saves work without changing any answer.

**Process gotchas** (harvest): `record-delta` must run after a phase's
completed flip, which overwrites the change set; a rebase at landing leaves
recorded change sets on unreachable commits, so re-record on the line and
expect `--force` for single-commit phases.

## Reconciliation Brief

### Per-slice (direct edit)

- **F-2**: `doctrine slice selector add` (design-target) for README.md,
  t/fixtures/answers.lisp, t/layers.lisp, t/lists.lisp, t/plan.lisp,
  t/restore.lisp; mirror them as § Code impact rows.
- **F-3**: `doctrine slice selector rm` t/fixtures/saver.lisp; drop it from
  § Code impact and § Rule-owned params → Boundary conditions (the saver
  fixture needs no change: the tree literal wraps its params).
- **F-4**: design.md § Rule-owned params → Interface:
  `container-with-rule-params` answers CONTAINER when ENTRY is EQUAL to its
  entry (RV-090 F-3).
- **F-5**: design.md § Code impact and § Rule-owned params: the three accessors
  and `current-rule-params-key` live in tree.lisp; `left-max-adjusted` in
  builtin-rules.lisp; give the build-order reason (POL-001). Commitment
  ledger: append a realisation variance for `left-max-adjusted`'s placement.
- **F-6**: design.md § Code impact: `move-divider (container factor delta)`;
  `selection-in-tree` answers SELECTION when its tree is already TREE; the
  `delta` command parameter type in commands.lisp.
- **F-7**: design.md § The column model → left-count and master-columns: the
  empty-container sentence says the entry handler answers :first, and the
  other handlers answer nil.
- **F-8**: design.md: `container-params` callers include `rebuild-container`,
  and there are four layout functions (`current-rule-params-key`). plan.lisp
  has three `rule-params` sites, show-camera among them. The hop and the
  mirror read column lengths, not `left-count`.
- **F-10**: design.md § adjust-left-max: when v′ = v, CONTAINER is answered
  unchanged and the stored cap kept.
- **F-11**: design.md § tree-move and (:replace …): ENTRY is required and may
  be nil. § adjust-left-max: the delta argument is any integer, clamped.

### Governance/spec (REV)

- None. REQ-009's criteria are met as designed; no ADR, policy or standard is
  contradicted. (Reconcile still checks REQ-009's status per its own process.)

## Reconciliation Outcome

### Direct edits applied

All edits are in `.doctrine/slice/019/design.md` unless stated otherwise.
The design run is locked, so the file was edited directly, with no adopt.

- F-2: design-target selectors added for README.md, t/fixtures/answers.lisp,
  t/layers.lisp, t/lists.lisp, t/plan.lisp and t/restore.lisp. Matching
  § Code impact rows added.
- F-3: the t/fixtures/saver.lisp selector removed. § Code impact and § Rule-owned params →
  Tests this section owes (the brief said Boundary conditions; the mention
  was here) now say the saver fixture needs no change, and why.
- F-4: § Interface: `container-with-rule-params` compares with EQUAL,
  citing RV-090 F-3.
- F-5: § Interface, § Where the work sits, § adjust-left-max and § Code
  impact: the accessors and `current-rule-params-key` are in tree.lisp, and
  `left-max-adjusted` is in builtin-rules.lisp. Each placement gives the
  build-order reason (POL-001). Commitment ledger: a realisation variance on
  C-159 (PHASE-04).
- F-6: § Code impact: `move-divider (container factor delta)`, the identity
  answer from `selection-in-tree`, and the `delta` parameter type (also in
  § adjust-left-max).
- F-7: § The column model: entry answers `:first` and the other handlers
  answer nil.
- F-8: the `container-params` callers now include `rebuild-container` and
  four layout functions. plan.lisp has three `rule-params` sites, including
  `show-camera`. The hop and the mirror read column lengths.
- F-10: § adjust-left-max: the formula gains the no-op line. When v′ = v
  the container is unchanged and the cap is kept.
- F-11: § tree-move: ENTRY is required and may be nil. § adjust-left-max:
  DELTA may be any integer, and the clamp bounds it.

`doctrine slice conformance SL-019`: 0 undeclared, 0 undelivered.

### REVs completed

- REV-024 (`reconcile-sl-019`) is done. It amends ADR-004 (per-rule params,
  the `mirror` trait, three-column master-stack), SPEC-002 (params, the
  `(:replace …)` step answer, the master-stack row and paragraph, tree
  edits) and REQ-035 (a `(:replace …)` criterion), and moves REQ-009 to
  active. Source: SL-019 design § For reconcile, which this brief left out;
  the user chose to reconcile it in this pass (2026-12-08). Notes on CPT
  and DEC records, SL-017's design and backlog items are recorded in
  revision-024.md.

### Not reconciled here

- F-1 (property seed) belongs to SL-021 (ISS-024). `*property-seed*` stays
  at 20260102.
- F-9 was already fixed during the audit.

Reconcile pass complete; hand off to /close.
