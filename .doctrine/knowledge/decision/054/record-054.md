# DEC-054: Exit rule is one keymap property (one-shot, sticky, on modifier release); cancel keys are injected into every non-root keymap

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Note 2026-12-04 (user, after disposal): "supporting both esc + C-g seems sensible as abort". Default cancel keys widened from ("Escape") to ("Escape" "Ctrl+g").

Note 2026-12-20 (user, IMP-044): space joins the default cancel keys, so they are
("Escape" "Ctrl+g" "space"). Each shipped mode had bound space to `leave-keymap` itself.
An on-release mode gets it with its held modifiers, as it does the others.
