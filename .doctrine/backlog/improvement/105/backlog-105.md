# IMP-105: Rule kind: a defining form that registers a rule, its docs and stability mark, and joins the cycle (REQ-040)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

REQ-040, DEC-223. The machinery exists (`rule-traits` on the symbol,
`*rules*` as the cycle list); this adds the front door: a defining form that
defines the rule function, declares traits, documentation and stability mark,
and registers it so cycle-rule offers it. Built-in rules move to the same
form (PRD-003 OQ-2). Related: IMP-035 (rule-author API package).
