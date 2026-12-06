# ISS-007: A focus command that lands on the focused window does not take the keyboard back from a layer surface

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From RV-027 F-1 (code review of IMP-039, commit a7bf9a4). Read it with
`doctrine review show RV-027 -f F-1`. Still live 2026-12-05.

`send-focus` (src/wm/seat.lisp) sends `focus_window` only when `seat-focus`
differs from `seat-sent-focus`. A focus command that resolves to the window
already in focus (one window in the cell; `focus-in-tree-order` wrapping;
`focus` / `focus-last` landing on the current window) sends nothing, so a
layer surface holding non-exclusive focus (a launcher) keeps the keyboard.
The protocol lets the WM take focus back at any time.

Cause: "last sent" serves two purposes: "river already has this" (intended)
and "the user did not ask for focus" (not intended). Possible fix: user focus
commands clear the sent marker, so they always send while passive manages
stay silent.

Severity minor: focus_none still dismisses the launcher. Decide whether the
behaviour is wanted before fixing.

## Resolution

Fixed 2026-12-06 by SL-012 PHASE-03, commit 632b9672 (`take-focus`: user focus commands clear the sent marker so they always send focus_window; DEC-129).
