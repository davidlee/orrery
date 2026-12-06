# IMP-080: master-stack master position and entry

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found in the navigation survey (2026-12-06). REQ-009 (`in-progress`) says:

1. "Master position can be left, right, or centre; centre splits the remaining
   width between two stacks."
3. "Whether a new window becomes the master is configurable."

Built today: `master-stack` places the first child on the *left* at `:ratio`
and ignores the master's own weight; `master-stack-entry` makes a newcomer the
master only when it travels `:right`. There is no right or centre position and
no switch for entry. So two of REQ-009's three criteria are unimplemented, not
merely unpolished.

Cheapest paths, in order of cost:

- **Right** — `mirror` (SL-014: reverse a container's child order) puts the
  first child on the right, but reverses the stack with it. A rule-level
  `:master-side` param is honest and small: one branch in `master-stack`, and
  `tree-set-param` already exists to set it (though no command exposes
  `set-param` — IMP-019).
- **Centre** — genuinely two stacks, so a new rule or a composed tree
  (IDE-003's "master layouts as composed trees" is the structural answer).
- **Entry** — `master-stack-entry` already receives `:entry-policy` through
  `&rest inputs`; exposing it as a param is a small change.

Not a navigation command, which is why it is not in SL-014; but it is the
layout surface those commands will be used against.

Related: REQ-009, IMP-023 (rule-owned params), IMP-026 (rule geometry
accessors), IMP-055 (declared params), IMP-051, IDE-003.
