# REV REV-018 — REQ-016: one box per window for now; per-occurrence boxes are the intended direction

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

Raised in SL-016 design inquiry, 2026-12-07, after reading RFC-001 for
alignment. RFC-001's third thesis says each occurrence of a window has its own
size and position. REQ-016 criterion 4 and QUE-004 give a floating window one
box per window. The user's position (2026-12-07): per-occurrence boxes are
correct in the long term; one box per window is accepted for SL-016; the cost
of the later change is bounded by reading and writing the box through an
accessor that takes the cell (DEC-180); and REQ-016 should state the direction.

Basis: the user's reply "approved" (2026-12-07) to the wording below.

## Change

REQ-016 (modify), criterion 4.

Before:

> A floating window keeps one remembered position and size, wherever it is
> shown.

After:

> A floating window keeps a remembered position and size. For now there is one
> per window, wherever it is shown. The intended direction is one per
> occurrence, so that a window can float in different places in different
> contexts (RFC-001); until then the box is read and written by cell and
> window, so that the change stays small.

## Follow-on, outside this REV

- QUE-004 gains a dated note: its answer (per window) stands for v1, and the
  direction is per occurrence.
- DEC-180 already records the accessor that bounds the change. No edit.
- IMP-094 holds the later change to per-occurrence boxes.
