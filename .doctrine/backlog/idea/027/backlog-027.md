# IDE-027: Audit operation policy: six cases and one conflict pair

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

The audit RFC-004 T9 asks for: six cases (move outside the root; move into a
full container; move to a window in another cell; focus at an edge; `group`
with no neighbour; `split` at a boundary), each classified by stage, scope and
strength, plus one conflict pair of two resolutions.

**Done 2026-12-09.** The result is in `.doctrine/rfc/004/rfc-004-tensions.md`,
§T9 "The audit", and the cases that could be run are in
`.doctrine/rfc/004/rfc-004-audit-cases.lisp`. In short:

- seven of twelve grid cells hold a mechanism; container holds none, session one;
- every choice among kinds of outcome sits with the operation, a row the
  four-scope vocabulary lacks;
- a refused subject (a precondition) fits none of the three strengths, and
  nothing is liftable on purpose;
- the conflict pair collapses by order, because the cascade is already
  nearest-first; a real contest needs a policy wrapped round a rule, which is T1.

T9 stays open. The audit disputes three claims and decides none; the user has
not yet reviewed it. ISS-029's sketch follows from "what a report must carry".
