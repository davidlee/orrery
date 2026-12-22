# IMP-085: A non-string argument to a string parameter answers 'internal', not 'bad-arguments'

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

Resolved as done. Evidence: `parse-string-argument` returns NIL for non-strings (src/model/control.lisp:136-138) [read]; `parse-argument` treats NIL as parse failure (model/control.lisp:279-291) [read]; `validate-request-arguments` answers `:bad-arguments` (model/control.lisp:294-310) [read]; wire rejects other non-string types as `:malformed` (model/control.lisp:215-221) [read]; parser tests (t/control.lisp:192, 867) [read].

