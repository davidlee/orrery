# REV REV-069 — REQ-014 follows ISS-087: directional focus prefers what lies beside

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

ISS-087 changed how directional focus chooses: among the windows wholly past the focused
one's edge, those level with it now win over a nearer one that is not. DEC-018 is amended.
REQ-014 and SPEC-002 still state the plain nearest centre.

## Changes

- REQ-014 (modify), the acceptance criterion on directional focus:
  - before: "[...] use only those candidates. Focus the candidate with the nearest
    centre. [...]"
  - after: "[...] use only those candidates; and if any of these overlaps the focused
    window's extent across that direction, use only those. Focus the candidate with the
    nearest centre. [...]"
- SPEC-002 (modify), § Plan queries and operations:
  - before: "Prefer those whose near edge reaches or passes the starting window's far
    edge. Within the preferred set, or within all eligible candidates if that set is
    empty, choose the closest centre by squared distance."
  - after: "Prefer those whose near edge reaches or passes the starting window's far
    edge, and among these the ones that lie beside it: whose extent across the direction
    overlaps its own. Within the narrowest of these sets that is not empty, choose the
    closest centre by squared distance."

## Approval

The user approved this wording on 2026-12-28 (reply "y").
