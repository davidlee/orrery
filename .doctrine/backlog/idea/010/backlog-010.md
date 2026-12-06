# IDE-010: Revisit auto-collapse: drop it, or make compaction an explicit action, once structure is observable

## Problem

`normalise` runs after every edit and collapses a transparent one-child
container into its child (ADR-004 §3-4). The author is not sure this is a good
simplification; it looks closer to an ugly edge case (2026-12-05, SL-009
design). The reason it exists is that hidden structure surprises the user, so
the tree removes structure nobody can see. That reason is a lack of
observability, not a property of the model.

Evidence from SL-009: collapse makes identity depend on the path taken.
Grouping all children of a transparent container under a new rule collapses
the outer container, so the result has a new id; `set-rule` gives the same
picture and keeps the id (DEC-087).

## Idea

After IDE-009 makes structure visible, revisit auto-collapse. Expected
outcomes (author): it is not needed, or it becomes an explicit action
("compact") only. Removing empty containers is a separate rule and may stay.

## Cost

A change here revises ADR-004 and SPEC-002, and every edit and test that
relies on a normalised tree.

Note 2026-12-07 (SL-014 close, C-195): add the one-child wrapper root. A move
that enters a container can leave the root with a single container child;
SL-014 keeps it (DEC-174 dropped the hoist, superseding DEC-167). Whether to
compact it belongs here.
