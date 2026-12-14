# REV REV-034 — PRD-002: add 'run', the siblings a seat selection covers (DEC-251)

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

REV-033 added PRD-002's *anchor* row, which says a seat selection's run
extends from its anchor. PRD-002 has no entry for *run*. DEC-251 (a selection
carries its run as an extent) and IMP-141 (item commands act on the run as one
item) use it throughout, as do the code and the selection-mode command text.
The user asked for the entry on 2026-12-14 ("PRD-002: add run").

## Changes

- **PRD-002** (primary), glossary, § Seats and focus: a new row after
  *anchor*.
  - After: `| run | The contiguous siblings a seat selection covers: its anchor, and the siblings from it to the run's far end, on either side (DEC-251). A run of one is the anchor alone. Item commands act on a run as one item, and container edits act on the container holding a run of several. Raising the selection drops its run. |`
