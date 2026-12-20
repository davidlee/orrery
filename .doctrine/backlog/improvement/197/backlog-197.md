# IMP-197: bind-keys: add rows under headings to a keymap without replacing it

Wanted by the user, 2026-12-20: most of their root binds are defaults now, so the config
should add to `*root-keymap*` and not redefine it. With `bind` alone that is one call a
row, each with a quoted target and its own `:heading`.

`(bind-keys KEYMAP ROW...)` takes `defkeymap`'s rows, headings included. It has no mode
options: they describe the whole keymap. `defkeymap` is the same rows over an empty
keymap, and `bind` is one row, so all three share `binds-adder`.

**Known cost.** `defkeymap` resets, so a row deleted from a config goes when the file is
loaded again. With `bind-keys` it stays bound until `unbind` or a restart. Documented in
docs/keys.md; a way to reset to the shipped keymap only if this annoys.

Left, with the user after they promote: list the rows of `bindings.lisp` that differ from
the defaults, and move those to `bind-keys`.

**Config moved, 2026-12-20:** `bindings.lisp` is two `bind-keys` forms. Its root rows went from
158 keys to 56; a dump of every root key was the same before and after.
