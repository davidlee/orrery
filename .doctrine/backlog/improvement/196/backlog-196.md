# IMP-196: defkeymap takes a docstring, so a mode's help has a description

Wanted by the user, 2026-12-20, from IMP-195. No sketch agreed yet.

`defkeymap` takes no docstring, so `doc` in the keymap event is null for every
shipped mode and the mode panel's header (`orrery/keys`) has no description. The
user's config works round it with `(setf (documentation 'resize-mode 'variable) …)`
for five modes, three of them shipped.

## To settle

- **Where it goes.** A bare string between bindings is a heading (IMP-193), so a
  string first in the body already means a heading, not a docstring. A mode option
  beside `:exit`, such as `:documentation`, avoids the clash.
- Each shipped mode then gets one. The event and the panel need no change: both
  carry `doc` already.

Afterwards, with the user: the `setf documentation` lines in `init.lisp` go.
`shell-mode` and `layout-rule-mode` are the config's own, and take the option.

## Built, 2026-12-20

Agreed with the user: the mode option `:documentation`, evaluated. It is set once the
keys and options have parsed, before the keymap is posted. Left out, the variable keeps
its documentation, so a config that redefines `*root-keymap*` keeps the shipped text.
Every shipped mode has one.

Left, with the user after they promote: the `setf documentation` lines in `init.lisp`.
`shell-mode` and `layout-rule-mode` take the option, or move to core (IMP-198).

**Config retired, 2026-12-20:** the `setf documentation` lines are gone, and both modes are core's.
