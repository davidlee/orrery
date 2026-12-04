# IMP-036: Tests independent of the default config

User rule (2026-12-04, SL-006 design): "no tests must depend on the default
config. If I change default config and a test fails, it was written wrong."

Known violations (found 2026-12-04; not a full sweep):

- `t/bindings.lisp:249` `default-keys` — presses the shipped Super+Return,
  Super+Tab, Super+Shift+q.
- `t/commands.lisp:533-538` — counts the shipped root keymap's keys (34) and
  checks each default binding.
- `t/commands.lisp:189` — asserts `*resize-step*` is 1/20.
- `t/shutdown.lisp:65` — reads `*root-keymap*` for Super+F11 (check whether
  it binds its own or relies on the default).

Fix: each test binds its own keymap or `let`-binds the variable it needs; a
sweep of `t/` for other reads of default keymaps and `defparameter` values.
SL-006 writes its new tests this way from the start.
