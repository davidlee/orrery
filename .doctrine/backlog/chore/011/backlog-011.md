# CHR-011: ADR-002 and RSK-003 cite stale code names (src/session.lisp paths; EVALUATE-OR-WARN)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found 2026-12-04 authoring SPEC-001. ADR-002 § References cites
`src/session.lisp`, `src/mailbox.lisp`, `src/river.lisp`: now
`src/session/session.lisp`, `src/model/mailbox.lisp`,
`src/river/river.lisp` (DEC-014 split). RSK-003 names `EVALUATE-OR-WARN`
in `src/wm/wm.lisp`: now `evaluate-cell` in `src/wm/cell.lisp`. ADRs are
living records (PRD-002 § Scope), so update their references; RSK-003's body
is free-form.

## Resolution

Done 2026-12-07: ADR-002 § References names the split paths; RSK-003 names
`evaluate-cell` in src/wm/cell.lisp, in its body and its residuals. An earlier
fix (commit 4a635cf, 2026-12-05) sat on a side line that never merged.
