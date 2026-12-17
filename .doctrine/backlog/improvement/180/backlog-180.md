# IMP-180: The plan's floating input pairs each entry with the box the entry already holds

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

IMP-094 put a float's box on its floating entry, a `child`. The pure layer is still given
`((child . box) ...)` (DEC-189), built by `floating-input`, though each `child` now holds
the same box. The list of children would do: `plan-floating`, `show-floating`,
`floating-order`, `floating-input-entry`, `same-floating-p` and `drag-live-p` lose a
`car` or `cdr`, and `floating-input` and `floating-input-entry` go, as `cell-floating`
and `floating-entry` answer.

Found while building IMP-094 and left out of it: its agreed sketch does not name it, and
some 80 uses in the tests change with it. Best before IMP-093 is promoted from a
prototype, since that adds users.
