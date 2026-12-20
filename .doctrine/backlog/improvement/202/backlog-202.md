# IMP-202: layout-rule-mode's s makes the root a strip without selecting it first

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the user, 2026-12-20. In `layout-rule-mode` (`Super+o`), every letter but `s` acts
on the selection, or on the focused window's container, with nothing to select first. `s`
gives `run-h`, the scrolling strip, which is allowed only at a cell's root. So it is
refused unless the root is selected first, and the selection then stays.

Sketch, agreed with the user 2026-12-20: bind `s` to `strip` (IMP-201, `Super+Shift+s`) instead of
`(apply-rule run-h)`. `strip` makes the root a strip whatever is selected. One row in
`src/commands/keymaps.lisp`, and its row in `docs/keys.md`.

Built 2026-12-20 as sketched. `strip`'s own tests (`t/commands.lisp`) cover the
behaviour; no test reads the shipped keymap (STD-001), so none was added. Unit,
integration, perturbation, Luau and lint runs are green.
