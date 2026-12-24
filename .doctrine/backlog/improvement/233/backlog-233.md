# IMP-233: A command reloads the project registry, so edited projects need no REPL

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Context

Seen during SL-050's audit hand check (2026-12-24). After editing the project
declarations (`edit-projects` opens `*project-registry-file*`), the only way to
load them into the running session is to evaluate `(orrery-user::reload-projects)`
in a REPL, or to reload the whole config. `edit-projects`' docstring says so.
No command or key does it.

## Shape

Config, not shipped (PRD-003): a `defcommand reload-projects` in
`~/.config/orrery/projects.lisp` that calls `reload-projects` and notifies how
many projects are active. Optionally `edit-projects` could reload on the
editor's save, but a command is the small step.

If projects are promoted into orrery, the command goes with them.

## Resolution (2026-12-24)

The personal config now registers `reload-project-registry`, available from
project mode (`Super+a r`), the command picker and `orrery reload-project-registry`.
It calls the existing transactional registry loader on the WM thread and reports
the active project count. The existing Lisp loader remains available.
`PROJECTS.md` documents the workflow. Isolated registry checks and a command
smoke check passed; the running session has not been reloaded or exercised.
Carry this command and binding into the eventual project promotion.
