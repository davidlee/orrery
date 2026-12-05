# REV REV-010 — reconcile SL-009

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

SL-009 (stable ids) gave containers and windows minted ids and keyed tab bars
by container id. Its design deferred the governance text to reconciliation
(design § Code impact, "Governance to revise at reconcile"); RV-044 F-1 and
its Reconciliation Brief carry it. The user agreed the drafted passages and
records on 2026-12-05 (reply: "agreed"), the SPEC-001 row included.

## Reconcile narrative

- [RV-044 F-1] **ADR-004** (modify, manual landing): §1 the container shape
  gains the id, with one sentence on stamping (DEC-084, DEC-087). §6 "not as
  an identity across plans" now holds for the entry's container object only; a
  container is followed across plans by its id.
- [RV-044 F-1] **SPEC-002** (modify, manual landing): § The layout tree — the
  shape gains `id`; new paragraph "Container ids" (keep, drop, mint;
  `stamp-ids`; the cell stamps; one minter; `find-container`; path
  dependence). § From tree to plan — "Consumers need a separate identity"
  becomes the id and the `(:bar id)` key (DEC-088). § Source boundaries —
  `chrome-key-ordinal` removed (deleted in SL-009; stale text in the same
  record), `ids.lisp` named, an evidence row for ids and the minter.
- [RV-044 F-1, extended with the user's agreement] **SPEC-001** (modify,
  manual landing): § The cell and its plans — the cell holds its minter;
  `make-cell` and `edit-tree` stamp; `announce-window` mints window ids
  (DEC-092). Not in the brief: SPEC-001 owns the cell, and its text omitted
  the minter.

Outside this REV (knowledge and backlog records are not REV targets; REV-008
and REV-009 precedent), under the same agreement: DEC-042 and DEC-064 gain
dated notes (`doctrine knowledge edit --body-mode append`); IMP-029 resolved
(done), fulfilled by SL-009.
