# DEC-059: SL-006 verification: pure tables for modes and the switcher, hand-built seats for the appliers, one wtype run per gesture headless, one manual nested-river check

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Note 2026-12-04 (user): "no tests must depend on the default config. If I change default config and a test fails, it was written wrong." Every case above uses test keymaps, test commands and let-bound settings: the switcher case binds its own entry key to switch-window and its own on-release keymap; the passthrough case builds its own passthrough-style keymap (sticky, no cancel, no eating); cancel cases bind the cancel-key setting. A unit test checks that switch-window declares the keymap it enters (DEC-061). Codex review (2026-12-04) adds: stop while a mode is armed, without a key press first, then check the next unbound key reaches a window (inq-stop-order).