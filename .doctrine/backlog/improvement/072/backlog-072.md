# IMP-072: Key repeat for bindings that opt in (volume, brightness, resize)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-06 from the user's umbriel binds. river's xkb bindings protocol
leaves repeat to the WM: it sends `pressed`, then `stop_repeat` or `released`
("if the window manager has been repeating some action since the pressed
event"). orrery handles only `pressed` (src/river/river.lisp), so a held key
acts once.

Wanted for volume and brightness keys (IMP-070) and resize-mode's grow/shrink
keys. Repeat must be opt-in per binding: a held Super+Shift+q must not close
window after window. umbriel's equivalents: `repeat = false`, `cooldown_ms`.

To decide: where the opt-in lives (on the command, or on the binding, which
IMP-019 also reshapes); rate and delay (river_seat / xkb config, or orrery's
own); a WM-thread timer, which orrery does not have yet.
