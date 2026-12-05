# REV REV-009 — reconcile SL-008

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

SL-008 (container selection) built the seat selection, its commands and the
selection outline. Its design deferred the governance text to reconciliation
(design § Code impact, "Records to reconcile"); RV-041 F-8 and its
Reconciliation Brief carry it. The user agreed the drafted passages and
records on 2026-12-05 (reply: "agreed").

## Reconcile narrative

- [RV-041 F-8] **SPEC-002** (modify, manual landing): § Tree edits — the
  `tree-set-rule` row names `container-with-rule`; a new paragraph
  "Container edits through a selection" (`edit-lineage`,
  `edit-through-selection`, `set-rule` / `cycle-rule` defaulting to the
  selection, an explicit DEC-020 target voiding it). § Concerns — the
  "Container selection" bullet ("SL-008 is designing…") is settled and
  becomes "Swap across containers (IMP-028)". The brief's alternative
  (a § Command surface set-rule row and OQ-1) does not exist in the current
  text; nothing to change there.
- [RV-041 F-8] **PRD-002** (modify, manual landing): the four terms of
  SL-008 design § Defined terms (DEC-079) — *selection*, *seat selection*,
  *selection's window* in the Focus table; *selection outline* in Chrome;
  *chrome* gains the selection outline.

Outside this REV (knowledge records are not REV targets; REV-008
precedent), landed with `doctrine knowledge edit --body-mode append` under
the same agreement, as dated notes: DEC-029, DEC-020, DEC-037, DEC-077,
DEC-041, DEC-069, DEC-064, DEC-011, DEC-030, DEC-008, DEC-074, CPT-005.
