# CHR-019: Default-perturbation run has no rows for split-mode and group-mode

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found in SL-014 design (inq-8, 2026-12-06). `scripts/perturb-defaults.lisp`
`*keymaps*` lists root, switcher, passthrough and resize-mode, the keymaps
"the shipped config defines". `src/commands/commands.lisp` also ships
`split-mode` and `group-mode` (defkeymap), which have no emptied-keymap row, so
POL-002's run never checks that a test depends on their default bindings.

Fix: add the two rows, run the perturbation run, fix any test it exposes.
Check whether the omission was deliberate (e.g. one-shot modes judged covered)
before adding.

Related: POL-002, SL-014 (adds a `shape-mode` row).

## Done, 2026-12-20

Both rows added with IMP-198, beside `layout-rule-mode` and `shell-mode`. The run passes,
so no test depended on them. `root-keys-mode` has none: it binds nothing, so emptying it
changes nothing.
