# DEC-378: Super+Alt+MouseLeft also runs drag-under-pointer; a pressed binding records its modifiers as known and down

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

## Amended (IMP-188, 2026-12-20)

The shipped keymap also binds `Super+Shift+MouseLeft` to `drag-under-pointer`, with a
perturbation row of its own. The seed is unchanged: it covers the whole watched mask.
