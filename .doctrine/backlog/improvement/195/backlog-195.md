# IMP-195: Key help as a core plugin, orrery/keys, and Super+Shift+slash at root

Part 3 of promoting IDE-038 (root key help) and IDE-029 (key help for a mode).
Sketch agreed by the user, 2026-12-20.

## What

- `contrib/noctalia/keys`, id `orrery/keys` (DEC-386): the mode panel and the root
  panel, from the config's `noctalia/keys`, and a service that follows the keymap
  event (IMP-194) and opens and closes them. It reads the binds with
  `orrery --json keymap NAME` (IMP-193).
- Families are folded in the plugin: binds that differ only in a side or a number
  share a row. So is the key labelling (`←`, `PgUp`). Both are pure Luau, tested
  by `just luau-test`.
- `root-keys-mode`, one-shot and empty, on `Super+Shift+slash` at root.

Afterwards, with the user and once promoted: retire `root-keys.lisp`, the key help
section of `init.lisp` and `noctalia/keys` from the config.

## To settle in the work

- Which modes show a panel: the config lists them (`*key-help-modes*`), leaving out
  the switcher and passthrough. A plugin setting would do.
- `noctalia.runStream` follows the event stream; `panel-open` takes a context but
  `togglePanel` does not.
- `doc` in the keymap event is null for every shipped mode: `defkeymap` takes no
  docstring. The config sets its modes' docs with `(setf documentation)`.
