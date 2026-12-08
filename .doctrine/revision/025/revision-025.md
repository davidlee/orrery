# REV REV-025 — reconcile SL-020

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

SL-020 (scrolling strip) landed `run-h`, a root-only rule over a camera the
cell owns, applied by a pure `show-camera` step after evaluation. Accepted
governance still lists `run` as unbuilt, has no `root-only-p` trait, and
evaluation as `evaluate` then `show-floating`. The changes follow RV-093's
Reconciliation Brief (F-6, from SL-020 design § For reconcile). User approval
of the texts below: "agreed", 2026-12-08.

## Proposed texts

### ADR-004 (modify, manual)

- **A1, §2 rule table**: the `run` row → "`run-h` | root only: every child
  one fixed width, `:width` of the viewport, and the full height, left to
  right; the strip may run past the output, and a camera the cell owns shows
  the part around the focus (DEC-217, DEC-218). `run-v` is not yet built |
  scrolling strip".
- **A2, §2 traits**, before `mirror`: "`root-only-p`: the rule may sit only
  at a cell's root (DEC-217). `set-rule` and `group` refuse it below the
  root, `cycle-rule` skips it there, and `tree-move` never wraps such a root
  (DEC-222);"
- **A3, §6 plan**: add the field "camera — the camera its tiles and container
  entries were moved by; nil in the empty plan".
- **A4, §7**: "The cell's rule plan is `evaluate` followed by a pure
  `show-floating` step" → "The cell's rule plan is `evaluate`, then a pure
  `show-camera` step, then a pure `show-floating` step". Add: "`show-camera`
  moves a strip root's tiles and container entries by the camera that follows
  the focus, kept within the strip's ends, and records it in the plan; on any
  other root the camera is the origin and nothing moves. Floats, appended
  after it, stay fixed to the viewport (DEC-218, DEC-219)." Diagram label:
  "evaluate, show-camera, then show-floating".

### SPEC-002 (modify, manual)

- **S1, built-in rule table**, new row `run-h`: "Columns left to right from
  the rect's left edge, each `:width` of the rect's width (default 1/2) and
  its full height; weights are ignored. The strip may run past the rect's
  right edge. `:margin` (default 32 px) is read by the camera step, not by the
  rule." | "Horizontal, keeps one child, root only".
- **S2, after the master-stack paragraph**: "`run-h` names one handler,
  `run-move-edge`, which claims every edge between its columns: an edge move
  never resizes them (DEC-028)."
- **S3, § Rule traits and handlers**: add "The `root-only-p` trait marks a
  rule allowed only at a cell's root (DEC-217, DEC-222)."

### REQ-013 (modify, manual; status pending → in-progress, auto)

- **R1**, a note in requirement-013.md: criteria 1 and 2 verified by SL-020
  (t/neighbour.lisp, t/cell.lisp, the river check, RV-093 F-1); criterion 3
  (width presets) stays open. No coverage cell: coverage is per requirement,
  and "verified" would overstate a partial delivery.

## Outside this REV (same approval)

Dated notes, "2026-12-08, SL-020 reconcile":

- **CPT-003**: `run-h` built (`run-v`, `grid` not yet); traits gain `root-only-p`.
- **DEC-018**: an off-screen column on a strip stays `visible-p`, so focus
  reaches it and the camera follows.
- **DEC-192**: SL-020 delivered REQ-013 criteria 1–2 without placement
  classes; IMP-052 stays open on its own merits.
- **DEC-219**: its "not clamped" clause is superseded by DEC-218's amendment
  (RV-093 F-9). Not in the brief; raised at reconcile, user agreed.

## Reconcile narrative

Landed 2026-12-08, as proposed above.

- **ADR-004** (modify, manual): A1–A4 landed ([RV-093 F-6]).
- **SPEC-002** (modify, manual): S1–S3 landed ([RV-093 F-6]).
- **REQ-013**: status pending → in-progress auto-landed by `revision apply`
  (rec 009); R1 note landed ([RV-093 F-6]).
- Outside the REV: notes on CPT-003, DEC-018, DEC-192 and DEC-219 landed.
