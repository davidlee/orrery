# Review RV-113 — reconciliation of SL-024

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

An audit of SL-024 against its design, its plan and its own governance
obligations. The slice claims to be implemented: eight phases, all green at
their boundaries, gates green on the current tree, and a fresh shape — rings
raised as screen chrome (DEC-242) — landed in PHASE-08.

### What was held the slice to

1. **Design conformance.** Every section of `design.md` (revisions 70, 76, 77,
   and PHASE-08's DEC-242) against the code, judged from observed behaviour,
   not from the suite's say-so.
2. **Criterion coverage.** The plan's exit and verification rows, and the
   commitment ledger's `satisfied_by` graph, against what the phases actually
   did. Two `verify-vt` rows are red; the ledger's last extraction predates two
   design revisions and two phases.
3. **Governance.** The design's §7 requires ADR-004, SPEC-001, SPEC-002,
   SPEC-003 and PRD-002 revised "with the slice so the new published plan and
   chrome contracts are authoritative together". Commitment C-48 is `deferred`
   with exactly that note. Nothing has been revised.
4. **Conformance registry.** Delivered, undeclared and over-forecast paths
   against `slice-024.toml`'s selectors, and the source-delta boundaries they
   are judged by.

### Evidence taken

Gates, run by the seat on the current working copy:

| check | result |
| --- | --- |
| `doctrine check gate` | unit suite green, lint 0 warnings (POL-001) |
| `doctrine slice verify-vt 24` | 33/35 PASS; PHASE-02/VT-2 and PHASE-07/VT-5 FAIL |

Observations read straight from the model, not from assertions (an accordion
`(a b c)` focused on `b`; a tabbed root under a shown maximised zoom; an
accordion whose folded child is a `share-v` container):

- Rings are `(:screen x y)` chrome items, four per shown item, raised after
  every bar and before every float. A folded strip's ring is live while its
  client is hidden — DEC-242's whole point, now witnessed.
- The ring band of an item does paint over the rows of the bar below it: `b`'s
  top ring occupies rows 18–20 of `a`'s strip. The give-way relation still cuts
  a ring's top against a bar outside its item.
- **`ring-strips` publishes rings for placements the picture does not show.** A
  shown maximised zoom leaves `a` hidden with a 316×196 rect; `plan-item-rects`
  says the picture shows `b` alone, yet `a` gets four ring strips at screen
  positions. As decorations these were harmless (river took them off screen
  with the window); as screen chrome they are painted over the zoom. The same
  predicate gap duplicates four surfaces per inactive tab.
- A folded *container*'s strip is a visible bar whose subject is the container,
  so no window carries it: `plan-item-rects` names only the open child, and
  directional focus cannot land on the strip. Clicking it works.

### Where the bodies were

- The registry of "what the picture shows" has two definitions —
  `plan-item-rects` and `ring-strips` — that agreed while rings were
  decorations and disagree now that they are chrome. That is the one defect
  here with a visible consequence.
- The slice's authored bookkeeping (plan.md's phase table, the commitment
  ledger, the orchestration sketch) stopped at revision 70 / six phases.
- Two plan criteria name keywords or states the plan itself, or a decision,
  forbids; the behaviour they mean is pinned under other names.
- The governance half of the design was always going to land at reconcile. It
  has not landed yet, and reconcile is the only place it can.

### Dispositions and surfaces

Every finding ends `verified` on this ledger. What reconcile writes:

- **design.md (direct edit, per-slice):** the ring is screen chrome with an
  empty input region; it frames the *shown* item, and a placement the picture
  does not show has neither item nor ring; the raise order is bars, then rings,
  then floats; the give-way row no longer claims an equal-subject cut among
  tiled bars; the tab separator's colour is named or declared free; §7's impact
  table drops `src/model/resize.lisp`.
- **Governance (REV):** ADR-004's plan representation and ring ownership,
  SPEC-002's rule/plan/style contracts and its five-rule list, SPEC-001's
  render description, PRD-002's chrome terms, SPEC-003's extension points.
- **Knowledge:** settle QUE-014 against DEC-242; correct the memory that still
  teaches rings are decorations; mint the backlog item for a folded container's
  strip; conclude RV-111.
- **Registry:** `doctrine slice selector rm` for three over-forecast paths, and
  the two degenerate boundaries rewritten so the deltas attribute the code
  their commits actually changed.

## Visual repair follow-up

The user confirmed three defects in live crops after the initial audit.
F-13 through F-15 track a covered title seam, a broken lower corner and the
missing outer two rows of the focus ring. Each case reproduced before the fix
under headless River with the same RGB values in the contested rows.

The repair in `b72ffd2c` uses shown plan items for rings. Unfocused tiled
ring paint stops at the focused item, and the focused tiled ring sits above
the other tiled rings. The focus frame paints the configured 1px inner border
along the client perimeter. The focus ring retains its position immediately
outside that border. Layout and focus calculations do not move the item.

For reconciliation, update design sec-02 and the render description to record
focused tiled ring priority, clipping against the focused item, and the inner
border continuing from title to client. Give-way still applies to unfocused
rings and the existing float case. Include `t/zoom.lisp` in path attribution
for F-1's fullscreen visibility witness.

### Shared tabs and both stack edges

The next desktop screenshots clarified F-16 and exposed F-17. In b8069f21
a shared bar that directly titles a full tab pane becomes part of that pane's
frame. Its client fills the space below the bar. Hidden direct panes keep
equal proposals. A shared bar over a split gives no individual descendant a
frame spanning the split.

For reconciliation, record the shared pane rule in design sec-02 and its
test expectations. Unfocused tiled rings render below bars and still show
outside the stack. The focused tiled ring renders above bars. Both vertical
edges of a bar continue through the last row when the following bar supplies
the seam. Record the same draw order in the governing render description.

The user confirmed the promoted b8069f21 desktop rendering looks good after
reload. The desktop confirmation closes the visual replay for F-13 through
F-17.

## Synthesis

All eight phases are complete and the ledger's 17 findings have verified
dispositions. The evaluator publishes bars in child order. The WM associates a
folded strip's live surface with its target, and the headless River test
`a-press-on-a-folded-strip-opens-its-child` exercises the unbound press through
expansion. Commits `b72ffd2c` and `b8069f21` repair the shown-item predicate,
the shared tab frame and the stack seams. The red-to-green River pixel evidence
and the desktop confirmation are recorded above. Directional navigation to a
folded container's visible strip remains the follow-up in F-9.

The default workspace is based on `ef45e002` and includes the initial RV-114
repairs from `e316cf1a`. `main` at `f14951f1` and `sl024-rv114` also contain
the final RV-114 verification and the ISS-032 float-ring stacking change.
The default workspace's copy of RV-114 still shows F-2 through F-5 open. Carry
the final repair and matching ledger forward when bringing these lines together
for closure. The two lines have separate test evidence.

The default workspace passed `doctrine check gate` (12,553 checks, zero lint
warnings), `just integration` (1,094 checks), and `just perturb` (12,553 unit
and 1,094 integration checks). The unperturbed runs took 5.6 s and 83.6 s
against advisory budgets of 5 s and 75 s. The perturbed runs took 5.7 s and
84.5 s.

On the default workspace, `doctrine slice verify-vt 24` now passes 34 of 35
checks. PHASE-02/VT-2 passes with the later seam regression. PHASE-07/VT-5
still asks `t/style.lisp` for `default-style`. The two tests F-7 names for
that criterion are absent on both lines. A one-off SBCL probe verified six
checks on the default workspace. `style-with` preserved a supplied border
colour and rejected an invalid colour. The shipped style has a 20px bar, the
configured tan border, and two unreserved rings of widths 1px and 2px. The
authored criterion still needs a plan amendment consistent with DEC-048.
`doctrine slice conformance 24` reports 31 matched paths, 31 undeclared paths
and three undelivered selectors. F-4 and F-5 explain the two empty delta ranges
and distinguish the two unused selectors from the missing attribution for
`t/tree-literal.lisp`.

## Reconciliation Brief

### Per-slice (direct edit)

- `design.md` sec-01, sec-02 and sec-06 (F-1, F-8, F-13–F-17). Describe
  rings as independent screen surfaces with empty input regions. Frame only
  shown items, including a shown folded strip whose client is hidden. Include
  a shared tab bar in the frame of its full direct pane, with equal size
  proposals for hidden direct panes and separate descendant frames under a
  split. State that the focused tiled ring paints over neighbouring bars,
  unfocused tiled ring paint stops at the focused item, and bars draw above
  unfocused tiled rings. Record the continuous 1px client inner border and
  carry both bar side borders through the last row of a shared seam. Name the
  tab-face fill as the separator colour. Describe give-way for the cases the
  flush geometry still permits and drop the claim of an equal-subject cut
  between flush tiled bars.
- `design.md` sec-07 (F-4, F-5). Mirror the repaired selector registry and
  the attributed fullscreen visibility witness in `t/zoom.lisp`. Remove
  `src/model/resize.lisp` from the impact table.
- `commitment-ledger.toml` and research baseline (F-2, F-3). Refresh extraction
  against the reconciled design, carry the PHASE-07 and PHASE-08 criteria and
  proofs, and append variances for the geometry and ring-role changes. Preserve
  existing quotes and IDs. Keep C-48 deferred until the governance changes
  land.
- `plan.md` and `orchestration.md` (F-6). Update the readable plan to eight
  phases and derive its counts from the refreshed records. Bring the
  orchestration summary up to date or mark its six-phase table as historical.

### Governance/spec (REV)

- ADR-004 and SPEC-002 (F-2, F-8). Specify the ordered bar list in the
  published plan, placement bar requests, call-local style parameters and the
  stored-parameter reserve callback. Add `accordion` to SPEC-002's built-in
  rule list and document the title and folded-strip style controls.
- SPEC-001 and PRD-002 (F-2, F-13–F-17). Describe titles, strips and shared
  tab bars, the shown-item frame and the applied chrome order. Use the float
  stacking in the reconciled source. The ISS-032 repair on `main` raises each
  float with its own ring, in plan order.
- DEC-224 and DEC-236 (F-2, F-8). Bring the ownership relation into line with
  DEC-233 and carry the sizing and bar publication rules for maximisation,
  fullscreen and overlay into the governing text. F-2's early brief names
  `SPEC-003`, which is absent. SPEC-002 already owns the technical rule
  contract and PRD-003 covers the public rule extension point. Record the
  public behavior there if the change needs a product-level amendment.

### Registry and remaining follow-through

- F-4 and F-5. Use `doctrine slice record-delta 24 PHASE-02 --commit b0cd5332`
  and `doctrine slice record-delta 24 PHASE-08 --commit 8b607d7f`. Both are
  single code patches. Re-run conformance, keep `t/tree-literal.lisp` when it
  reads as delivered, and use `doctrine slice selector rm 24` for the unused
  `src/model/resize.lisp` and `t/fixtures/pointer.lisp` design selectors. The
  existing pointer fixture is still relevant to the press witness. Attribute
  the visual repair commits and add `t/zoom.lisp` with
  `doctrine slice selector add 24 --intent design-target t/zoom.lisp` where
  the corrected delta requires it. Keep the code selectors scoped to the code
  and test paths the slice delivered.
- F-7. Take PHASE-07/VT-5 through a plan amendment. Preserve its existing ID
  and cite the current style and chrome witnesses. Use the one-off probe for
  the shipped appearance and identify any remaining explicit-style assertions
  required by the amended criterion. `verify-vt` reads the authored mandate.
- F-8 to F-11. Reconcile QUE-014 with the final tiled and floating order and
  correct the obsolete chrome-role project memory named in F-11. Conclude the
  verified RV-111 design pass. File the folded-container directional-focus
  follow-up against SL-024 and DEC-027. The DEC-245 citation in F-9 concerns
  `showing-cell` and belongs to SL-025.
- F-12. Keep one copy of the ring fixture preamble in `t/chrome-applier.lisp`
  if both copies still exist on the closure tree.

## Reconciliation progress

- The merged candidate `b5956ba2` contains the completed RV-114 record, the
  ISS-032 stacking repair and closed SL-025. Its gate passed 12,555 checks
  with zero lint warnings. Headless integration passed 1,094 checks, and the
  all-default perturbation run passed both suites. It was promoted to `main`
  and `stable` and installed in the stable checkout.
- F-4 and F-5. Corrected the phase delta ranges and attributed the visual
  repair series through `b8069f21`. Conformance now reports 33 matched paths
  and zero undelivered selectors. The undeclared paths are governance
  artefacts and incidental operator paths. The pointer fixture remains
  scope-relevant.
- F-6. Updated `plan.md` for both late phases and marked the original
  orchestration sketch as historical.
- F-9 through F-12. Filed IMP-135, concluded RV-111, updated the chrome-role
  project memory, and checked that the duplicate preamble is absent from the
  merged `t/chrome-applier.lisp`.
- F-2, F-7, F-8 and F-13 through F-17. Prepared REV-027 and the design and
  verification amendment. The outcome below records what landed.

## Reconciliation Outcome

The user approved the published design and the PHASE-07 verification amendment
on 2026-12-11. The reconciled design records the shown-item frame, shared tab
pane, single-row seams, screen-ring input and tiled and floating paint order
(F-1, F-8 and F-13 through F-17). Its path table mirrors the corrected registry
(F-4 and F-5). The commitment ledger preserves earlier quotes and IDs, records
the revised commitments and includes proofs for the two late phases (F-3).
The research baseline references the original IDE-021 research and the audit's
verification evidence.

REV-027 is applied and done (F-2). ADR-004, SPEC-002, SPEC-001 and PRD-002
carry the governing plan and chrome contracts. DEC-042, DEC-088, DEC-224 and
DEC-236 carry reconciliation notes. QUE-014 is answered by the final tiled
and floating order. The related navigation gap remains with IMP-135.

For F-7, the original PHASE-07/VT-5 remains recorded as waived. VT-7 exercises
the explicit-style constructor and copy cases, and VA-4 records the one-off
shipped appearance check. `verify-vt` reports 35 pass and one waived. Historical
PHASE-08/EX-3 and VT-3 describe the initial stacking order. The approved
stacking change is recorded as a variance on C-61 and evidenced by F-13 through
F-17 and ISS-032.

The final source passed `doctrine check gate` (12,559 checks, zero lint
warnings), `just integration` (1,094 checks) and `just perturb` (both suites).
Integration took 83.0 s against its 75 s advisory budget. `doctrine validate`
passed. See the progress record above for the source-attribution and review
follow-through.
