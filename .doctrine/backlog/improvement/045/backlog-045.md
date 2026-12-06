# IMP-045: Warn when bind or defkeymap gets a target that names nothing

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Problem

`bind` and `defkeymap` accept any symbol as a target. A symbol with no
variable value is treated as a command, so a typo is accepted silently and
fails only on a key press, as an `undefined-function` error on the WM thread.

Seen 2026-12-05 during SL-006 VH-1: the user's config bound Super+p in
`*passthrough-keymap*` to `'leave-passthrough-keymap`, a function that does not
exist (`leave-keymap` was meant). Passthrough could not be left, and nothing
said why at bind time.

## Proposal

Warn, not error, when a symbol target is neither `fboundp` nor names a keymap
value. A warning still allows binding a command before it is defined, for
example in a config loaded in pieces. Check for an existing reason that
unbound symbols are accepted before choosing.

Place the check in one function that both `bind` and `defkeymap` call, next to
key parsing.

## Done

`warn-unresolved-target` in `src/session/keymaps.lisp`, called by `bind` and by
`defkeymap`'s expansion. It sits beside the two writers rather than next to key
parsing (the Proposal's suggestion): it reads `fboundp` and `keymap-target-p`,
and it is a diagnostic about a keymap's target, not about a key's spelling.
`defkeymap` warns in the caller's thread, before `update-keymap`, which runs its
function on the WM thread; a warning raised inside that function would reach the
WM thread's output, not the REPL that evaluated the form.
