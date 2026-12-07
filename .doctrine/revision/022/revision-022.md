# REV REV-022 — reconcile SL-018

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

SL-018 made the adjacent-context move and carry commands act on the
outlined container, and taught `tree-insert` to place a container. REQ-014
and SPEC-002 still describe the window-only behaviour. No behaviour changes
here; the records catch up with what shipped. User assent: "agreed"
(2026-12-08).

## Reconcile narrative

- [RV-086 F-4] REQ-014 (modify): new acceptance criterion — "With a
  container outlined, the adjacent-context move and carry commands act on
  that container; carry keeps it outlined in the destination." (DEC-212,
  DEC-214)
- [RV-086 F-4] SPEC-002 (modify), § Tree edits:
  - before: `tree-insert` | Add a window with weight 1. …
  - after: `tree-insert` | Add an item (a window, or a container with its
    structure, inner weights and id) with weight 1. …
  - new row: `remove-item` | Remove any item, a window or a container; not
    normalised. The tree itself when the item is absent.
