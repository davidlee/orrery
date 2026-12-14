# REV REV-033 — ISS-038: a group's incumbent and the seat selection's anchor (DEC-280)

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

DEC-280 (user, 2026-12-14) renames PRD-002's group sense of "anchor" to
*incumbent*: the member whose slot a group is inserted into, which becomes one
of the group's members. "Anchor" passes to the seat selection: the item it
stores (DEC-275), from which its run extends (DEC-251). ISS-038 found the
code and DEC-275 using "anchor" for the selection, against PRD-002's entry and
DEC-079. Renaming the group sense is about a third the size of renaming the
selection's (ISS-038 § Direction).

## Changes

- **PRD-002** (primary), glossary, § The layout tree.
  - Before: `| anchor | The member of a group whose place the group takes. |`
  - After: `| incumbent | The member of a group whose place the group takes: the group is inserted at its slot, and it becomes one of the group's members (DEC-280). |`
- **PRD-002**, glossary, § Seats and focus: a new row after *selection's window*.
  - After: `| anchor | The item a seat selection stores (DEC-275). When the selection covers a run of several siblings, the run extends from its anchor (DEC-251). Not a group's member: that is its *incumbent*. |`
- **SPEC-002**, § Tree edits, the `tree-group` row.
  - Before: "Replace the anchor's place with a container holding the members in
    the supplied order."
  - After: "Replace the incumbent's place with a container holding the members
    in the supplied order; the incumbent is one of them (PRD-002)."
- **SPEC-002**, § Insertion and grouping, weights paragraph.
  - Before: "members that were in the anchor's container"
  - After: "members that were in the incumbent's container"

Unchanged: PRD-002's reserved-terms row "anchor (of a chrome item)" → *origin*
is history of SL-005 and stays as written.

## Outside this revision

- Code: `src/model/tree.lisp` (`group-children`'s `incumbent-child`,
  `tree-group` and `tree-gather`'s INCUMBENT, `already-grouped-p`'s docstring),
  `src/model/side.lisp` (`side-ordered`), their tests in `t/tree.lisp` and
  `t/properties.lisp` (`apply-group`). `edit-run`'s docstring says the run's
  anchor is the gathered group's incumbent.
- Dated notes: DEC-026, DEC-078 (its title names `anchor-child`), DEC-079 (its
  "'anchor' is taken" reason reverses).
- Placement's "anchor tile": IMP-153.
