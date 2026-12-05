# IMP-057: Orphaned windows: a first-class view and command, so every window reachable has a verifier

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From `docs/GLIVER-VS-ARGEN.md` §7 (point 3) and §8 (OQ-2), re-read against the
tree as built.

PRD-001 states an invariant: every window river reports is reachable by the user
"in some context, as a scratchpad, or by an explicit 'show orphaned windows'
command". PRD-001 §6 adds that a window detached from its last context "remains
reachable (invariant) and is reported to the user". REQ-007's acceptance
criteria point at the invariant. There is no requirement, no backlog item and no
code for the command the invariant names. An invariant with no mechanism cannot
be verified, and the property tests of PRD-001 §7 have nothing to assert beyond
"the window still exists in `wm-windows`", which is not reachability.

The note's argen answer, which is the cheapest correct one: detach destroys the
membership, leaves the window alive, and recovery is `window list` plus
`attach`. argen ships even that as an `example/init` binding rather than a
first-class view, which the note calls "a poor user experience" and orrery
should not repeat.

So: one view. A command that lists windows in no cell of the current context
(with app id, title and id, picker-shaped per IMP-056), and a way to attach the
chosen one. That gives the invariant a face, gives the user somewhere to look
when a window disappears, and gives the property tests a concrete answer to
"reachable by what?".

Not this item: auto-attaching orphans to a named landing context, which is
IDE-012; and the close-context policy itself (move to previous context, or
refuse), which is PRD-001 OQ-2 and belongs to SL-010's design.

Trigger: SL-010's contexts design, which decides when detach and orphan happen
at all; the requirements for this command should be written before the contexts
slice closes, so the invariant is not left unverified.

## Relations

- `after` IMP-003.
- References IDE-012, REQ-006, REQ-007, PRD-001 OQ-2, ADR-005.
