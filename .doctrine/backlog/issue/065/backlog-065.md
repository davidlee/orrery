# ISS-065: The orrery facade omits six rule-traits readers that DEC-292 says it exports

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

DEC-292 and SPEC-005 say that every `rule-traits` reader is exported from the
`orrery` package. Six slots have been added since whose readers are not:
`stacked-p`, `weightless-p`, `refit`, `run-edge`, `run-rule` and `collapses`
(`src/model/rule.lisp`; the export list is in `src/packages.lisp`, pinned by
`*facade-exports*` in `t/layers.lisp`). A rule can still declare all of them
through `make-rule-traits` and `rule-traits-with`; only reading them needs a
reach past the facade.

Either export them, or narrow the statement. A test in the manner of
`every-settable-style-slot-has-a-facade-reader` would keep the two together.

Found in the design review of SL-046 (RV-275 F-7), which adds a seventh,
`cross-rule`, and exports it.
