# REV REV-057 — Name the shared project snapshot handoff in ADR-002

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

SL-053 introduces the independently loadable shared project registry (SPEC-008). It owns its own immutable published snapshots. The WM consumes a captured snapshot to interpret a context's project ID. A host reload task prepares declarations and staged exports outside the WM. ADR-002 enumerates shared handoffs exhaustively, so the decision should name this boundary before the first implementation phase that uses it.

## Proposed change to ADR-002, Decision

**Before**

> and the motion handoff, which says only whether a strip slides (DEC-341). Nothing else is shared.

**After**

> the motion handoff, which says only whether a strip slides (DEC-341); the independent project registry handle (SPEC-008), whose snapshot reference and publication coordination are protected by its own locks and whose published snapshots are immutable; and the project host's reload coordination, comprising the owner state lock, current ticket and commit state, outstanding task count, retirement state and commit gate (SL-053). Nothing else is shared.
>
> The project reload task prepares declarations and outputs off the WM thread. It reports completion through the existing mailbox. The WM thread owns the reported job status and context associations.

## Timing

Review and record user approval before applying this revision or beginning the first SL-053 implementation phase that depends on the handoff. Apply the approved change through Doctrine. No ADR text has been changed by this proposal.
