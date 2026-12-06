# RSK-010: No check that each shipped keymap target names a command or keymap

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

SL-007 PHASE-03 deleted `default-table-names-commands` (t/commands.lisp), a
copy of the shipped root keymap checked against itself (design § Test
independence, RV-029 F-3). Its `fboundp`/`boundp` arm was the only check that
each shipped binding's target exists. `defkeymap` / `keymap-bind` only
`check-type` the target as a symbol (src/model/keymap.lisp:57-60), so a typo'd
or removed command in src/commands/commands.lisp's keymaps fails nothing.

A fix must not pin the shipped table (IMP-036): e.g. a load-time check in
`defkeymap`, or a test that walks every keymap the commands file defines and
asserts each target is a command or keymap, without naming keys. Source: pi
review of PHASE-03, finding F-2.

## Closed 2026-12-06 — duplicate of IMP-045

IMP-045 carries the same defect: warn when `bind` or `defkeymap` gets a target
that names nothing. Its placement (one function both callers share) also
satisfies the constraint here — no check walks the shipped table, so IMP-036
stays respected. The risk is the diagnostic half of the same work, not a
separate hazard; it closes when IMP-045 lands.

## Landed with IMP-045

`warn-unresolved-target` (src/session/keymaps.lisp) is called by `bind` and by
`defkeymap`'s expansion, so each shipped keymap is checked as it is defined —
every one of them lives in a `defkeymap` form — and a REPL bind warns at once.
A warning, not an error: a config may bind a command it defines later. Nothing
walks the shipped table, so IMP-036 stays respected.
