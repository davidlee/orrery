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
