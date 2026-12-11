# REV REV-030 — SPEC-002, ADR-004, PRD-002: borders, shared seams, nested gaps and the accordion's one box

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

ISS-035 and IMP-137 (chrome borders and gaps) were built as a prototype and
kept. The user ruled on 2026-12-11 that the fixup is done and that the
governance follow-up needs no slice. DEC-249 records the rulings; this revision
brings the specs and ADR-004 into line.

## Changes

- **SPEC-002**, § From tree to plan. Before: a folded strip took no inset, and
  a container below a bar started one top inset below it. After: both
  statements go, and a new section, "Boxes, borders and gaps", describes the one
  box, the three borders, shared borders and where gaps apply.
- **SPEC-002**, plan table. A bar's bounds are always an inset box. Window
  entries record container lines; container entries record the layout rect and
  outline.
- **SPEC-002**, § Rule traits and handlers. Adds the `child-insets` trait.
- **ADR-004** § 2 adds the `child-insets` trait. § 6: a folded strip fills its
  inset box, where it said "takes no inset"; neighbours share a border at gap 0.
- **PRD-002**. New terms: inset box, nested gap, and the inner, outer and
  container borders. Inner gap, border box, window rect, ring and rule traits
  are corrected.
- **SPEC-001**, § Render sequence. Places the container borders in the stacking
  order.

## Outside the revision

DEC-036, DEC-037, DEC-224 and DEC-233 each gain a dated note. The README's style
table gains the new slots.
