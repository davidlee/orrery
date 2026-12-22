# IMP-123: A rule or param change that makes the layout fail to evaluate is refused

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Out of date in the text below:** dead lines: `edited-tree` is cell.lisp:140 not :115; `evaluate-cell` is :287-295 not :244-253; `set-param` is not a command.


Raised 2026-12-09 from RFC-004 T5 (when a plan is evaluated, and what happens
when it fails). Agreed by the user as the ideal: when a rule or param change
makes the layout fail to evaluate, the change is refused and the tree stays as
it was. Not scheduled.

## Why

Evaluation is on the publish path, so a failing rule is found after the edit
that caused it. `evaluate-cell` then warns and answers an empty plan
(`src/wm/cell.lisp:244-253`): every tile leaves the screen until the cause is
undone. RSK-002 is a recorded instance: a float `:ratio` set at the REPL made
every master-stack evaluation fail.

The cost that made a gate doubtful is measured (`rfc-004-tensions.md` §T5,
"The price"): an evaluation is at most 0.16 ms at 100 windows, and `focus`
already pays one per press (DEC-032).

## Sketch (not agreed)

- The commands that change a rule or a param (`set-rule`, `cycle-rule`,
  `cycle-root-rule`, `set-param`, and the param verbs such as
  `adjust-left-max`) evaluate the edited tree before storing it. `edited-tree`
  already gives the tree an edit would store without storing it
  (`src/wm/cell.lisp:115`).
- A failure is a refusal that changes nothing and names the rule and the
  condition, in the shape ISS-029 gave `tree-move`'s stop: inadmissible, with
  the constraint named. IMP-024 (rule-contract errors name the rule, contract
  and child) is the same information from the other side.
- Containment at publish stays, for failures no edit caused: an area change,
  a rule redefined at the REPL.

## Open

- Whether every tree edit is gated, or only rule and param changes. A move
  into a container whose rule fails for that many children is the case in
  between. The ruling covers rule and param changes only.
- Whether a config or a REPL redefinition of a rule can be gated at all:
  nothing calls orrery when a function is redefined.
- A slow user rule runs once more per gated edit.
- What publish-time containment does with the stored plan (keep the last good
  one, or empty it as now) is a separate question under T5.

## Governance to amend when built

SPEC-002 (arrangement engine) says rule authors are trusted to make their
declared traits agree with what the rule places. This item checks a rule's
result at a new point, so SPEC-002 needs a revision when it is built. RFC-004
T5 closed on this item, 2026-12-09.
