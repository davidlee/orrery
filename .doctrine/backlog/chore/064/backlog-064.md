# CHR-064: User config: three commands see only the focused display

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by SL-058 PHASE-17 in `~/.config/orrery`. After SL-058 is promoted, with two displays, `restore-blocked`,
`visit-emacs-window` and `emacs-editor` see only the focused display. Nothing changes with one display. Not before the
promotion: the old build has no cells of other displays to ask for.
