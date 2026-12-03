# RSK-002: A float :ratio set at the REPL makes every master-stack evaluation fail (rect slots are rational)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Source: SL-003 PHASE-03 review, F-11 (inference, unprobed). `rect` slots are
`rational`, so a rule computing with a float `:ratio` (e.g. `0.6` typed at the
REPL via `tree-set-param`) signals a type-error inside the rule; `arrange`
contains it, but every arrangement fails until the param is fixed. Option:
rationalise numeric params in `tree-set-param`, as `tree-move-edge` does for
deltas. Belongs with the commands (SL-003 PHASE-06) or later.

Checked by the PHASE-03 orchestrator: `tree-set-param` already converts a float
value with `rational` (src/model/tree.lisp), so the edit path is covered. Only a
tree built by hand with a float param would hit it. Closed obsolete.
