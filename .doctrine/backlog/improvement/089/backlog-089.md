# IMP-089: Keymap helper that binds an arrow block with and without Super

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`resize-mode` and `shape-mode` (SL-014, DEC-166) bind each arrow twice, bare
and with `Super+`, because Super is often still held from the prefix. A
`defkeymap` helper that binds an arrow block both ways would remove the
repetition. Related: IMP-044 (transparent root keys in a mode), which would
also remove the repeated selection keys in `shape-mode` (DEC-168). Source:
SL-014 design § shape-mode, C-196.

## Outcome

`defkeymap` takes several keys for one target, `(KEY... TARGET)`, so an arrow
and its `Super+` twin are one binding. The shipped modes use it. IMP-044 still
owns the repeated selection keys in `shape-mode`.
