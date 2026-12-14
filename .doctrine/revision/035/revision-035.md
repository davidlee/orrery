# REV REV-035 — reconcile SL-030

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

SL-030 (pads) added a pad tier to the display. The tech spec and the glossary
still describe a display that ends at the pinned tier. The user agreed both
rows on 2026-12-15.

## Reconcile narrative

- [RV-172 F-4, C-319] SPEC-001 § Shown cells, tiers and the active cell.
  Before: shown cells and tiers end with the pinned context's (floats).
  After: "then the shown pad's", and a hidden pad is not shown (DEC-281).
- [RV-172 F-4, C-319] PRD-002 glossary, entry `tier`. Before: "…then the
  pinned context's floats." After: "…then the pinned context's floats, then
  the shown pad's floats."

Landed directly, outside this REV (the REV refuses RFC and DEC targets):

- [RV-172 F-4, C-100, C-317, C-318] RFC-003 §2.2: sending neither fills the
  slot nor shows the pad (DEC-282); the pad commands ship in `src`, unbound
  (DEC-289). §2.5: summon focus is settled (DEC-283). §6: the REQ-038 clause
  needs no restatement; REQ-038 and PRD-001 hold as written. §7: the pad row
  is settled (DEC-278, DEC-283).
- [RV-172 F-1, C-320, user ruling 2026-12-15] DEC-263: an amendment note
  saying the keyboard follows an unpinned window into the base, and that
  detaching from a pad runs no departures. The pad-departure note already
  there covers C-320.
