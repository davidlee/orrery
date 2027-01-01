# ISS-070: The facade does not export the context and window parameter types, so an init file outside orrery cannot declare them

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found in SL-048 PHASE-04. Parameter types are keyed by symbol
(`define-parameter-type`, `src/session/command-table.lisp:229`). `string` is
`cl:string`, so it works from any package; `context` and `window` are
`orrery.commands` symbols the `orrery` facade does not export. An init file in
CL-USER (the fixture `t/fixtures/config-homes/project-attributes/orrery/init.lisp`)
therefore takes a context as a `string` designator, and `@id` does not resolve.
docs/control-socket.md "Adding your own commands" shows `(window window …)` as if
config could write it. Fix: export the shipped type names from the facade (and
document them; see CHR-051), or document the `orrery::` reach.

Seen again by SL-058 PHASE-17, which added the type `output`: the same holds for it, and orrery does not export
`define-parameter-type` either. docs/control-socket.md says that commands of one's own may use all of these, which is wrong
until this is repaired. Until then `orrery.commands::output` and its like work.
