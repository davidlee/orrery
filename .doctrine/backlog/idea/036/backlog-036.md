# IDE-036: Window clipboard: copy the selection's windows, paste them into another context

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

A prototype in the user's config (`~/.config/orrery/init.lisp`, "A window
clipboard"). `copy-windows` takes the selection's windows, or the focused one.
`paste-windows` attaches them to the current context and empties the
clipboard. One key pastes when the clipboard holds a window, else opens the
attach picker. A window closed since the copy is dropped.

Reaches: `orrery.commands::selected-run-windows` and
`orrery.commands::focused-window`, both promotion candidates. Tracked in
CHR-030's inventory.
