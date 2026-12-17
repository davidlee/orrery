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

## Done, 2026-12-17

- The plan holds the cell's floating list, a list of `child`. `floating-input`,
  `floating-input-entry` and `same-floating-p` went; `cell-floating`, `floating-entry` and
  `same-members-p` answer.
- `floating-window-box (floating window)` is new in the model. Without the pairs,
  `plan-box` and the cell's `floating-box` had the same body, so both call it.
- Why behaviour is unchanged: children are read-only, so the same child (EQ) has the same
  box, and the box comparison in `same-floating-p` had nothing left to decide.
- One test went, `floating-input-pairs-each-entry-with-its-box-in-stored-order`, with the
  function it tested.
- Not touched, as SL-038's: the functions that take a floating entry's item to be a window.
