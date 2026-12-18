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

## Copy and detach (the user, 2026-12-18)

A **copy and detach** binding is planned beside copy. Copy and detach, focus a
target, `split` to a side, paste-attach: the keyboard twin (CON-001) of RFC-007's
drop beside a window, since `attach-window` places by `entry-position`, which
takes the insertion hint (`src/wm/context.lisp:824`). Recorded in RFC-007, Q10.
