# IMP-242: set-window-attributes writes to every window a KEY=VALUE designator matches, where today several matches are refused

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-25 from zmux IMP-021 (zmux writes `zmux/project` and
`zmux/state` onto a session's window). Low priority.

A `KEY=VALUE` window designator names exactly one window; none or several
are refused (DEC-456). zmux addresses a session's window as
`zmx/session=NAME`. A session attached in two terminals matches two windows,
so the write is refused and neither gets the state.

The zmux agent's view, which the orrery agent shares: the fact is about the
session, and every window showing it is equally described, so the write
should reach all of them.

DEC-456 says the rule is for a designator that *names a window*, and that
its operator table can grow. Options, not chosen:

- `set-window-attributes` alone accepts several matches, since a merge is
  safe to apply to each; commands that act on one window keep the refusal;
- a second designator form or operator meaning "every window where".

zmux needs no change if the `KEY=VALUE` form stays and stops refusing for
this command. If the form changes, tell zmux (its IMP-021).
