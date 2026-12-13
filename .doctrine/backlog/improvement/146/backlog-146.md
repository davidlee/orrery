# IMP-146: Structured fields on tree query items, so clients need not parse the line

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`orrery --json tree` (SPEC-001; `src/commands/queries.lisp`, `tree-items`)
serves each item as `depth`, `kind`, `id` and `text`. Everything else is
inside `text`, the line `orrery tree` prints: a container's rule, params and
weight, and a window's app id, title, weight and focus mark (`*`). A JSON
client that wants any of these has to parse the line, which is formatted for
people (DEC-119).

**Evidence.** IMP-139's tree picker (`~/.config/orrery/noctalia/picker/pick.luau`,
the `tree` kind) parses the weight (`×n`) and the focus mark back out of
`text`. It also runs `orrery --json windows` only to join titles and app ids
by id. Before it, `pick-tree` in the user's config cut the `@id` out of the
line with `grep -o '@[^ ]*' | tail -1`.

**Proposal.** Add fields to each tree item and keep `text` as it is:

| kind | fields |
|---|---|
| container | `rule`, `params`, `weight` |
| window | `app_id`, `title`, `weight`, `focused` |

`depth` plus the depth-first order already gives each item's parent, so
`parent` is optional. Add it only if a client turns out to need it.

**Done when** the picker drops its parsing and its `windows` lookup, and a
test states the fields (STD-002: behaviour, not shape).
