# REV REV-031 — reconcile SL-029

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

SL-029 draws a pinned context above the current one, so more than one cell is
on display. SPEC-001, PRD-001 and PRD-002 assumed one shown cell. RV-147 F-12
lists what changes at reconcile (SL-029 design.md § Governance). The user agreed
the proposal on 2026-12-14 and added two items found while reconciling: PRD-002's
*current context* and PRD-001's OQ-10.

## Changes

- **SPEC-001** (primary). Manage step 4: a plan for each shown cell, sizes
  proposed per tier. New § Shown cells, tiers and the active cell: the pinned
  context (DEC-252, DEC-265), `shown-cells`, tiers and ownership (DEC-267,
  DEC-270, DEC-271), `showing-cell`, the active cell, `keyboard-focus`,
  `focused-cell` vs `presented-cell`. § Render sequence: each tier's operations
  bottom to top, then a hide for each window no tier places; each tier's stack
  raised in turn, the outlines once above every tier. Before: "orrery uses the
  stored plan … raises the primary seat's focused window".
- **PRD-001**. The reachability invariant gains "pinned". OQ-10 resolved: one
  mechanism (DEC-252); OQ-4 stays open.
- **PRD-002**. *current context* is the sequence's context whose cells are
  shown; a pinned context is shown but never current. New terms: *pinned
  context*, *tier* (plan layer, not source layer; QUE-015), *active cell*.

## Reconcile narrative

- [RV-147 F-12]: the governance list in SL-029 design.md § Governance. The
  decision records (DEC-115, DEC-252, DEC-256, DEC-259, DEC-182) take dated
  notes outside this revision, as REV-030 did.
- [user, 2026-12-14]: PRD-002 *current context* and PRD-001 OQ-10, outside the
  brief, added on the user's instruction.
