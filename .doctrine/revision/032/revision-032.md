# REV REV-032 — reconcile SL-031

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

SL-031 changes how the seat selection is stored and kept. It stores the item
it stands for, not a level (DEC-275). An edit through it re-finds that item by
keep-or-replacement (DEC-277). The command carries the kept selection across
the cell's id stamp only from the exact tree that was stamped (DEC-276).
SPEC-002 and PRD-002 still describe the level mechanism. RV-155 F-7 lists the
changes (SL-031 design.md § Governance owed at reconcile). The user agreed the
proposal on 2026-12-14 ("yes").

## Changes

- **SPEC-002** (primary), § Container edits through a selection. Before:
  "…calls `edit-lineage`, and returns the selection kept for the new tree
  (DEC-073)." After: the kept item is the old item if it survives, else what
  took its place (DEC-277; DEC-073's landing on the replacement). The command
  then carries the kept selection from the edit's tree to the tree the cell
  stored, only from that exact stamped tree, by the item's place on its
  window's lineage (`selection-in-tree`, DEC-276). A selection that another
  edit voided stays void (ISS-037).
- **PRD-002**, glossary:
  - *seat selection*. Before: "its focused window, or one of that window's
    ancestor containers". After: the item it stands for (its focused window, or
    one of that window's ancestor containers), stored as that item and not as a
    level (DEC-275).
  - *selection's window*. Before: "The window a selection names and is resolved
    from." After: the window a selection names. A seat selection applies only
    while its window is the seat's focus, and it stands for its stored item.
  - The word "anchor" is kept out of the glossary. DEC-079 reserves it for a
    group's anchor, although DEC-275 and the code say "anchor item".

## Reconcile narrative

- [RV-155 F-7]: the governance list in SL-031 design.md § Governance owed at
  reconcile. Decision and concept records (DEC-064, DEC-073, DEC-176, DEC-164,
  DEC-079, CPT-005) and RSK-011 take dated notes outside this revision, as
  REV-031 did. ISS-037 is resolved by status.
