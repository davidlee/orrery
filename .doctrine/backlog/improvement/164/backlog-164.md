# IMP-164: The commands query declares its parameters' fields, so the field type :objects can go

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`encode-field` (`src/model/control.lisp`) has two types for an array of objects:

- `:objects`, plists whose fields nobody declares. Its one use in `src/` is the `commands` query's `parameters`
  (`src/session/command-table.lisp`).
- `(:items . FIELDS)`, added for the event stream by SL-033 PHASE-05.

Declare the parameters as `(:items (name :string) (type :string) (optional :boolean))`, do the same for `parts` in
`t/control.lisp`'s test table, then delete `:objects`, `encode-object` and `encode-plain-value`. The replies stay the same.
A user's own query that uses `:objects` would break, so check the live config first. SL-033 left it because its plan pins the
existing encoding tests. Found in RV-185, F-7.
