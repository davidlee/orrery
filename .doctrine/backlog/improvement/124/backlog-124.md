# IMP-124: A container whose rule fails is laid out by a fallback rule, and the plan records the failure

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-09 from RFC-004 T5. Agreed by the user as the ideal: a
container whose rule fails at evaluation is laid out by a fallback rule, with
the failure recorded in the plan, in place of blanking the cell. Not
scheduled.

## Why

Today any failure in evaluation empties the whole cell's plan:
`evaluate-cell` warns and answers `(make-plan)` (`src/wm/cell.lisp:244-253`),
and `replan` empties the stored plan first (`:263-269`). Every window in the
cell leaves the screen. T5's contract is the opposite: no silent loss of
access to live windows.

With IMP-123's gate, the failures left are those no gated edit caused:

| cause | membership changed |
|---|---|
| a window arrives or closes and the rule fails at the new count | yes |
| the output's area changes | no |
| a rule is redefined at the REPL or in the config | no |

"Keep the last good plan" was killed on the first row: after an arrival it
lacks the new window, and after a close it holds a dead one that `arrange`
would propose a size to (inference from the code, not run). Emptying only the
failed subtree still hides its windows.

## Sketch (not agreed)

- The rule is called in one place, `rule-placements`
  (`src/model/plan.lisp:323`), which already signals `invalid-placements`
  naming the rule. Catch there, and lay that container's children out with a
  rule that cannot fail. The rest of the tree keeps its own rules.
- The plan records the failure on the container's entry: the rule and the
  condition. That is the first provenance record T6 asks for, and it gives
  chrome and `show-tree` something to show.
- IMP-024 (rule-contract errors name the rule, contract and child, and keep
  the original condition) supplies what the record should hold.

## Open

- Which rule is the fallback. It must hold for any child count and any rect;
  the first of `*rules*` is the user's choice and may be the rule that failed.
- A reserve that fails (`container-reserve`, `plan.lisp:310`) is a second
  call site with the same condition.
- A failure outside a rule (the camera, the floats) still reaches
  `evaluate-cell`'s handler. What that handler should do then is not ruled.
- RSK-003: a runaway recursive rule escapes error containment. Not changed by
  this.
- How the failure is told to the user beyond the plan: a warning once, or
  each time.
- Can be tried live first: a rule in the user's config that fails on demand
  and a wrapped `rule-placements`. One internal reach.

## Governance to amend when built

SPEC-002 (arrangement engine) says rule authors are trusted to make their
declared traits agree with what the rule places. This item checks a rule's
result at a new point, so SPEC-002 needs a revision when it is built. RFC-004
T5 closed on this item, 2026-12-09.
