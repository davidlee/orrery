# IMP-203: Ship the context and tree pickers, noctalia's launcher and its session panel with default keys

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From RFC-008's OQ-2, settled by the user 2026-12-20. Four keys of the author's config
open noctalia's own panels or orrery's plugin, which OQ-1 allows as defaults. Ship
their commands, one shell line each, and the keys:

| key | command |
|---|---|
| `Super+j` | `pick-context-panel` |
| `Super+Shift+t` | `pick-tree-panel` |
| `Super+Alt+space` | `toggle-launcher` |
| `Ctrl+Alt+Delete` | `open-session-panel` |

The config's fifth, `Super+Ctrl+comma` (`toggle-settings`), stays personal:
`shell-mode` has that command on `comma`.

The config's copies of the four commands and their rows retire after promotion.
Until then the running orrery lacks the commands, so they must stay.

Built 2026-12-20. `picker-panel-line` builds the pickers' shell line, shared with
`pick-window-panel`; the lines match the config's. No test was added: the commands are
shell lines, and no test reads the shipped keymap (STD-001). Unit, integration,
perturbation, Luau and lint runs are green. Not yet pressed in a live session.

Promoted 2026-12-20, and the config's copies retired. The config's keymaps, dumped
before and after, are identical.
