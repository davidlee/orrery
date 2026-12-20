# IMP-198: Ship shell-mode and layout-rule-mode with the default keymaps

Suggested by the user, 2026-12-20. Both live in their `bindings.lisp`. RFC-008 already
places them: step 6, group B.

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

## Built, 2026-12-20

Agreed with the user. `apply-rule` keeps its name and sits beside `group-span`, which
changes nothing with one window selected where `apply-rule` sets the container's rule.
The seven noctalia commands keep their names.

Changed from the config: the config's `shell-mode` had Super+l for the control centre and
plain l for the lock, so letting go of Super early locked the screen. Both now lock, and
the control centre is `o`.

`scripts/perturb-defaults.lisp` has rows for both, and for `split-mode` and `group-mode`
(CHR-019).

Left, with the user after they promote: retire the config's `layout-rule-mode`,
`shell-mode`, `apply-rule` and the seven commands; add `toggle-audio-sink` back with
`(bind-keys shell-mode ("Super+backslash" "backslash" toggle-audio-sink))`.

**Config retired, 2026-12-20:** both modes, `apply-rule` and the seven commands are gone from the
config, and `toggle-audio-sink` is a `bind-keys` row.
