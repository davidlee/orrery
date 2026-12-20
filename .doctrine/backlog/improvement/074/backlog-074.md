# IMP-074: Move the focused window to a context named by designator, without passing the window

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-06 porting the user's umbriel workspace keys
(`Mod+Shift+N` = window-move-to-workspace N) into their init file.

`move-window` takes `(window destination source)`, all optional, so a
destination alone cannot be passed: the init file calls the internal
`orrery.commands::focused-window` to fill the first slot:

```lisp
(bind "Super+Shift+1" (lambda () (move-window (orrery.commands::focused-window) 1)))
```

`attach-window` and `detach-window` have the same shape.

Options:

- A command `(move-to-context designator)` on the focused window, beside
  `move-to-next-context`, which already does this for the adjacent context
  (`window-to-adjacent`). Possibly `attach-to-context` likewise.
- Keyword arguments, `(move-window :to 1)`, defaulting the window to the
  focused one.

Interacts with IMP-019 (bindings with arguments): a named command taking a
designator would be the natural first case there.

## Sketch, agreed with the user 2026-12-20

The config's nine `Super+Shift+N` rows become defaults (RFC-008 step 6, group B).

- **Command** `(move-to-context DESIGNATOR)`: moves the selection there and the user
  stays. The by-number form of `move-to-next-context`, on the same code
  (`run-to-adjacent`, `move-items` in `src/commands/commands.lisp`): the run, else the
  selected container, else the focused window; nothing with the root selected. The
  config's `move-focused-window` moves only the focused window: the user chose the
  selection.
- A designator that names no context warns and moves nothing (`resolve-context`). The
  current context: nothing happens, for a container or a run too.
- **Keys:** `Super+Shift+1` to `9`, under "Context", beside `switch-context`.
- **Rename first:** `orrery.wm`'s `move-to-context` (one window) takes the name
  `move-window-to-context`, beside `move-items-to-context`. About 40 references: `src`,
  `t`, SPEC-003 and SPEC-005.
- **Tests:** one window, a run, the current context, a number with no context.
- **Docs:** docs/keys.md (§ Contexts).
- **Left out:** carry and attach by number.

After the user promotes: the nine rows in the config's `bindings.lisp` and
`move-focused-window` in its `commands.lisp` go, and CHR-030's inventory row is retired.

## Outcome, 2026-12-20

Shipped as sketched. `move-items-to-context` already does nothing when the source is
the destination, and one window answers `:unchanged`. A container of a float does not:
`move-items` refuses it before it compares contexts, so the command checks first.

The check compares with the context the keyboard is in, so with a pin focused the
current context's number unpins it there.

Promoted the same day. The config rows and `move-focused-window` are gone, and
CHR-030's inventory row is retired.
