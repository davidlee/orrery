# DEC-057: Built-in passthrough: Super+Escape toggles *passthrough-keymap*, a sticky keymap with no cancel keys and no eating

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

## Amendment, 2026-12-29: the key is Super+Shift+Escape

Read Super+Escape above, in the title, choice and context, as
**Super+Shift+Escape**: it enters passthrough from root and is the only key that
leaves it. Nothing else in the choice changes. The rationale's remark that
Super+Escape is also the switcher's injected cancel still holds of the switcher,
and no longer touches passthrough.

Why: Super+Escape is too easy to press by accident, and passthrough then looks
like a dead orrery. It happened on 2026-12-19 and 2026-12-29 (IMP-186, which also
adds a notice when passthrough starts).

Decided by the user, 2026-12-29.
