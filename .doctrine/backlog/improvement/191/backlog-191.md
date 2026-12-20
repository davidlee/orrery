# IMP-191: Default root keys for commands orrery already ships (RFC-008 group A)

RFC-008 step 4. Group A is the 20 keys of the author's config that run a command
orrery ships and the default root keymap does not bind.

## Proposal (2026-12-20, not yet agreed)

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

To decide:

- **`Super+o`:** move `shape-mode` to `Super+p` and leave `Super+o` unbound until
  `layout-rule-mode` is promoted (RFC-008 step 6).
- **`Super+Shift+q`:** drop it, as the config does, or keep it as a second key.
- **`stop`** (`Super+Ctrl+Shift+r` in the config): proposed to have no default
  key. Without the restart loop of `docs/session.md` it leaves river with no
  window manager, and no key works.

## Work

- The rows in `*root-keymap*` (`src/commands/commands.lisp`).
- `docs/keys.md` and `docs/contexts.md`, and the statements that these commands
  are unbound: `src/commands/tiers.lisp`, `src/commands/minimise.lisp`, SPEC-003.
- Check with `.doctrine/state/rfc-008/dump.sh`. No test reads the shipped keymap
  (STD-001). The author's config defines its whole root keymap, so it does not
  change.
