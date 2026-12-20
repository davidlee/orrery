# IDE-036: Window clipboard: copy the selection's windows, paste them into another context

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

A prototype in the user's config (`~/.config/orrery/init.lisp`, "A window
clipboard"). `copy-windows` takes the selection's windows, or the focused one.
`paste-windows` attaches them to the current context and empties the
clipboard. One key pastes when the clipboard holds a window, else opens the
attach picker. A window closed since the copy is dropped.

Reaches: `orrery.commands::selected-run-windows` and
`orrery.commands::focused-window`, both promotion candidates. Tracked in
CHR-030's inventory.

## Copy and detach (the user, 2026-12-18)

A **copy and detach** binding is planned beside copy. Copy and detach, focus a
target, `split` to a side, paste-attach: the keyboard twin (CON-001) of RFC-007's
drop beside a window, since `attach-window` places by `entry-position`, which
takes the insertion hint (`src/wm/context.lisp:824`). Recorded in RFC-007, Q10.

## Sketch, agreed with the user 2026-12-20

The config's clipboard becomes shipped commands (RFC-008 step 6, group B).

- **`copy-windows`**, `Super+c`: takes the selected windows, or the focused one. The
  config's second key, `Super+Alt+c`, stays there as a personal alias.
- **`paste-windows`**, `Super+v`: attaches the copied windows to the current context,
  focuses the first and empties the clipboard. A window closed since the copy is dropped.
- **Pasting with nothing copied** runs `pick-window-panel`, which ships too, under that
  name, with the config's noctalia command line. RFC-008's OQ-1 and OQ-3 rulings allow a
  default key to assume noctalia and orrery's plugin.
- **Left out:** copy and detach, which stays open here. The config's other two picker
  commands, `pick-context-panel` and `pick-tree-panel`, stay in the config for now.
- **Docs:** docs/keys.md, and contrib/noctalia/README.md, whose example defines
  `pick-window-panel` itself.

Built 2026-12-20. The three points left unchecked, and what was found:

- Where the clipboard lives: a slot of the WM, `wm-copied-windows`, not a global
  variable. ADR-002 gives state to the WM thread, and in the slot it ends with the
  session that holds the windows. A restart does not keep it.
- The prototype's fallback to the focused window was redundant:
  `selected-run-windows` already answers it, a float included.
- The order: pasting hands `attach-to-context` the whole list, which places one run in
  the order copied. Window by window, the `:first` policy would reverse them. One
  difference from the prototype: of several windows the context already holds
  minimised, only the first is opened, since only it is focused.

Promoted 2026-12-20. The config's clipboard form, `pick-window-panel` and its `Super+c`
and `Super+v` keys are gone, with the same keymaps before and after; `Super+Alt+c` stays.

Copy and detach built 2026-12-20 as **`cut-windows`**, `Super+Shift+c`: `copy-windows`,
then `detach-window`. A test covers the whole gesture: cut, focus a target, split to a
side, paste. Nothing is left here.
