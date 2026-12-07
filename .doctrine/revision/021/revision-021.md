# REV REV-021 — reconcile SL-016

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

SL-016 (floating core) shipped a cell with a tree and a floating list, a
per-window box, and a rule plan of `evaluate` then `show-floating`. Accepted
governance still described floating boxes on the cell and plan completeness
of `evaluate` alone. The changes are listed in SL-016 design.md § "Records to
change at reconcile". User agreement: 2026-12-07 ("agreed", on the reconcile
proposal for RV-075).

## Reconcile narrative

- [RV-075 F-6] **ADR-004** (modify, manual):
  - § 4: the hint applies when its target is the cell's tiled anchor, its
    most recently focused tiled window (DEC-025, DEC-190). Before: "its
    target is the focused window at that insert".
  - § 7 and its diagram: the cell holds a floating list of `child` entries;
    the window holds the box; the rule plan is `evaluate` then the pure
    `show-floating`, and `evaluate` is unchanged. Before: "floating boxes on
    the cell; the evaluator merges those boxes".
- [RV-075 F-6] **ADR-005** (modify, manual): a cell owns its floating list. A
  membership is a tree leaf or a floating entry. One exception: the floating
  box is per window, shared by every cell where the window floats (REQ-016
  criterion 4; per-occurrence boxes are IMP-094). The Negative bullet's
  per-window list gains the box.
- [RV-075 F-6] **REQ-038** (modify, manual): `evaluate`'s statement and
  criteria are unchanged. The statement gains the rule plan. Two criteria
  are added: rule-plan completeness, and the fallback stated apart.
- [RV-075 F-6] **SPEC-002** (modify, manual): the "future work" line no
  longer names floating windows.

Outside this REV (knowledge and backlog records are not REV targets; REV-012
precedent), under the same approval: CPT-001 body; dated notes on DEC-025,
095, 096, 100, 128, 137, 145 and DEC-180..188 (DEC-181 also records
Super+Alt+v); IMP-053 resolved; a note on IMP-090.
