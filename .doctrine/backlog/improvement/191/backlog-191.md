# IMP-191: Default root keys for commands orrery already ships (RFC-008 group A)

RFC-008 step 4. Group A is the 20 keys of the author's config that run a command
orrery ships and the default root keymap does not bind.

## Keys (agreed by the user, 2026-12-20)

| key | command |
|---|---|
| `Super+1` to `Super+9` | `(switch-context 1)` to `(switch-context 9)` |
| `Super+Shift+m` | `minimise` |
| `Super+Alt+m` | `restore-last` |
| `Super+Alt+Shift+m` | `detach-minimised` |
| `Super+Ctrl+l` | `pin` |
| `Super+F1`, `Super+F2`, `Super+F3` | `(toggle-show-tier :floats)`, `:pinned`, `:pad` |
| `Super+Shift+r` | `cycle-column-width` |
| `Super+q` | `close-window`, in place of `Super+Shift+q` |
| `Super+p` | `shape-mode`, in place of `Super+o` |

Decided with them:

- **`Super+o`** is unbound until `layout-rule-mode` is promoted (RFC-008 step 6).
- **`Super+Shift+q`** is dropped; `Super+q` alone closes a window.
- **`stop`** has no default key. Without the restart loop of `docs/session.md` it
  leaves river with no window manager, and no key works.

## Done (2026-12-20)

- 19 keys added, 2 removed: the shipped keymaps went from 176 to 193 lines in
  `.doctrine/state/rfc-008/dump.sh`, with no other difference. The author's config
  dumps the same as before.
- The shipped keymaps moved from `commands.lisp` to `src/commands/keymaps.lisp`,
  loaded last. `*root-keymap*` now names commands of `tiers.lisp` and
  `minimise.lisp`, and `defkeymap` warns of a target that is not defined yet.
- README, `docs/`, SPEC-003, SPEC-005 and SPEC-006 follow.
- Unit, Luau, lint, integration and the default-perturbation run are green. No key
  has been pressed in a live session.
