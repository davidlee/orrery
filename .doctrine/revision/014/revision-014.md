# REV REV-014 — reconcile SL-013

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

SL-013 (fullscreen and maximise) built what DEC-149 deferred to reconcile: governance records what was built. User assent at reconcile, 2026-12-07 ("agreed").

## Reconcile narrative

- [RV-065 F-8, DEC-149] **ADR-004 §1.** The tree now also holds, on each child, the occurrence's zoom marks (DEC-143, DEC-157; `child` in `src/model/tree.lisp`).
  - Before: "The tree holds structure, order, weights and rules. It holds no pixels." / `child = (container | window, weight)`
  - After: "The tree holds structure, order, weights and rules, and on each child the occurrence's zoom marks (DEC-157). It holds no pixels." / `child = (container | window, weight, marks)`
- [RV-065 F-8, DEC-149] **REQ-019 acceptance criterion.** A window shown fullscreen covers the bar by design (DEC-146: river draws fullscreen above the top layer).
  - Before: "With a bar reserving space at an edge, no tiled window overlaps the bar."
  - After: "With a bar reserving space at an edge, no tiled window overlaps the bar, except a window shown fullscreen (DEC-146)."

Not in this REV: amendment notes on DEC-027, REQ-014 (→ DEC-137) and DEC-041, DEC-043 (→ DEC-146) are direct edits (SL-012's pattern; user assent for REQ-014's note). REQ-015 keeps `pending` until IMP-053 (RV-065 F-9).
