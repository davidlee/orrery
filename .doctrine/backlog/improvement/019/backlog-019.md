# IMP-019: Keymap targets that carry arguments

Raised by the user during the SL-003 design (2026-12-04): "I wonder if 'no
arguments' will prove to have exceptions eventually. Umbriel has plenty of
commands which take an argument."

Today a keymap target is a function of no arguments (SL-002). An
argument-taking function such as SL-003's `(set-layout rule)` or
`(move-edge edge delta)` is bound through a lambda, which is anonymous: it
has no name or documentation to show in a key listing (DEC-019 wants named,
documented extension points).

Decide whether a binding may name a command with arguments, for example
`("Super+m" (set-layout overlay))`, and how such a target prints and is
introspected. Note `defkeymap` currently evaluates a non-symbol target
form, so the syntax needs care.

SL-003 ships eight nullary `grow-*` / `shrink-*` commands over
`move-edge`; with this item they could become bindings of one command.
