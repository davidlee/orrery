# REV REV-019 — REQ-007: the orphans query and attach-window are how a window in no context is reached

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

IMP-057 (2026-12-07). PRD-001's invariant says every window river reports is
reachable "in some context, as a scratchpad, or by an explicit 'show orphaned
windows' command". REQ-007 criterion 3 pointed at the invariant and named no
mechanism, so nothing verified that a single orphan could be reached.
`attach-orphans` (DEC-096) recovers orphans only in bulk. The `orphans` query
now lists the orphans as picker items, in the same shape as `windows`, and
`attach-window` brings back the chosen one into any context. Tests in
`t/control.lisp` cover it: the sole members of a closed context are listed and
its shared window is not; one chosen orphan is recovered into a chosen context
and the others stay.

Basis: the user's reply "yes" (2026-12-07) to the IMP-057 sketch, whose item 4
was this criterion, recorded by a revision record.

## Change

REQ-007 (modify), criterion 3.

Before:

> A window attached to no context remains reachable (see invariants).

After:

> A window attached to no context remains reachable (see invariants): the
> `orphans` query lists every adopted, open window in no context, as the
> `windows` query lists it, and `attach-window` with one of them brings it
> back into a chosen context while the other orphans stay.
