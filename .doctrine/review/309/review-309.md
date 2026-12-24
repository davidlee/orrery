# Review RV-309 — reconciliation of SL-047

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Conformance audit of SL-047, a prototype run (`PROTOTYPE.md`): hand-written design and
plan, no phases, no criteria ids. Surface: the primary working copy, `ec6b568e` and then
`11a9de2c` with F-1's fix. No earlier review covered this code, so this pass reads the
whole delta as it stands.

Lines of attack:

1. What starts a fold, besides a focus change: a resize, a move, a drag.
2. The gaps the notes name: a press in mid-fold, the cost, the special variable.
3. Governance that knows only a strip's slide.
4. Evidence: gate, integration and `just perturb` (POL-001, POL-002).

## Synthesis

The accordion's fold was built as a prototype for IMP-103 on 2026-12-22 and accepted by
the user that day, and again on 2026-12-25. The exit is **promote in place**.

The shape holds: render evaluates the cell again with the accordion's children at
in-between edges, so each client's clip and its bar come from one plan.

One defect was found and mended (F-1). A fold started on any change of the edges, so
dragging the divider under an accordion left it easing behind the pointer, drawn over its
neighbour. It now eases only the edges between its children.

Two gaps in the notes closed as sound: a press in mid-fold (F-5) and the cost (F-6).

Evidence at `11a9de2c`: gate 33,257 and 451 checks, 0 failing, lint 0; integration 2,006
checks, 0 failing; `just perturb` passes.

Accepted consciously:

- The fold reaches evaluation through a special variable (F-7), owned by IMP-103.
- No conformance registry (F-9).

Standing: F-1's fix was shown by a probe on the fixtures, not yet seen on a screen.

## Reconciliation Brief

### Per-slice (direct edit)

- `slice-047.md` (F-3): impact, scope, non-goals and outcome, in place of the template.
- `design.md` (F-3): hit-testing reads the frame plan; what starts a fold (F-1).
- `notes.md`: F-1, F-5 and F-6 under the gaps; the Harvest section.
- IMP-103: the gaps F-1 and F-6 closed. It stays open for the motion of single windows.

### Governance/spec (REV)

- ADR-002 (F-2): the motion handoff also says whether an accordion folds.
- ADR-004 § 6 (F-2): the frame plan of a cell whose accordion folds.
- SPEC-001 (F-2): manage step 4 proposes from the display at rest; the render sequence
  advances folds, then strips; the handoff.
- SPEC-002 (F-2): the accordion's params; the easings; the frame plan.
- SPEC-003 § Tiers (F-2): who reads `target-tiers`.
- PRD-002 (F-2): frame plan and ticker.

## Reconciliation Outcome

### Direct edits applied
- `slice-047.md`: written, in place of the template (F-3).
- `design.md`: hit-testing, and what does not start a fold (F-3).
- `notes.md`: the gaps closed by F-5 and F-6; the Harvest section.
- IMP-103: the cost measured; an accordion that is moved or resized.
- Relation: SL-047 references (concerns) SPEC-001.

### REVs completed
- REV-062: done, approved by the user in session on 2026-12-25. ADR-002, ADR-004, SPEC-001,
  SPEC-002, SPEC-003 and PRD-002 (F-2). All hand-landed.

### Withdrawn / tolerated / follow-up
- F-1, F-8: fixed in `11a9de2c`; DEC-488 records F-1's rule, with the user's agreement.
- F-4: fixed in the audit. F-7: IMP-103. F-9: tolerated.
