# IMP-198: Ship shell-mode and layout-rule-mode with the default keymaps

Suggested by the user, 2026-12-20. Both live in their `bindings.lisp`. RFC-008 already
places them: step 6, group B. No sketch agreed yet.

## layout-rule-mode (config: Super+o)

Its one command, `apply-rule` (config `commands.lisp`), groups the selected run under a
rule, else sets the container's rule. It reaches `orrery.commands::selected-run`, so it
becomes a core command first. `Super+o` is free in the defaults.

## shell-mode (config: Super+Shift+comma)

In core already: `toggle-bar`, `lock-session`, `toggle-display-power`.

Config commands, each one `noctalia msg` line, to promote: `toggle-control-center`,
`toggle-dnd`, `toggle-clipboard`, `toggle-settings`, `toggle-wallpaper`,
`toggle-notifications`, `reset-mic-volume`.

Stays in config: `toggle-audio-sink`, a script of the user's (RFC-008, OQ-1's ruling). The
config adds its row with `bind-keys` (IMP-197).

Each mode gets a `:documentation` (IMP-196); the config's texts are in `init.lisp`.
