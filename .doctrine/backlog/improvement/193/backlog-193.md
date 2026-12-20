# IMP-193: Keymap headings, and a keymap query: orrery keymap

Part 1 of promoting IDE-038 (root key help). Sketch agreed by the user, 2026-12-20.

## What

- **Headings.** A bare string between `defkeymap` rows heads the rows after it.
  `bind` takes `:heading`. Rebinding a key keeps its heading unless another is
  given. The heading sits beside the target in a keymap's flat list, so lookup
  does not change. The comment headings of the shipped root keymap become strings.
- **Query.** `orrery keymap [NAME]`, root by default. One item per command under a
  heading: `heading`, `keys`, `command`, `arguments`, `doc`, `summary`. Items of one
  heading come together, those with none last. `--json` is what the plugin reads
  (IMP-195).
- **Finding a keymap by name.** `update-keymap`, the one writer of keymap
  variables, records the name. Origin and stability marks stay with IMP-104.

Families (`Super+1` to `Super+9` as one row) are left to the plugin, so the CLI
lists every command.

## Done (2026-12-20)

- `defkeymap` heading strings, `bind :heading`, `keymap-rows`, and the `keymap`
  query (`t/keymap-query.lisp`). Line fields may now be `:symbol` or `:strings`.
- The shipped root keymap is under 12 headings; its keys and targets are the same
  set as before. The author's config dumps the same keymaps, and still uses its own
  `define-headed-keymap`, so its headings are not in the query until it moves to
  `defkeymap` (IMP-195).
- `summary` is the docstring's first line, as in the `commands` query (SPEC-001),
  which often stops mid-sentence. The prototype panel shows the first sentence;
  the plugin can take it from `doc`.
- Unit, Luau, lint, integration and the default-perturbation run are green. The
  query has not been asked over the socket of a live session.
