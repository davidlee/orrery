# IMP-098: Move the focused window to the adjacent context and follow it there

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`move-to-next-context` / `move-to-previous-context` move the focused window
and leave the user where they are. Add a variant that moves the window and
then switches to the destination context, with the moved window focused
there.

Sketch (src/commands/commands.lisp):

- Extract `focus-in-context (window context)` from `focus-window`'s seat
  branch (`switch-to-context` + `user-focus` in the context's cell).
  `focus-window` then calls it with the MRU context that holds the window.
- `carry-to-next-context` / `carry-to-previous-context`:
  `window-to-adjacent` with a function that runs `move-window`, then
  `focus-in-context` on the destination. Focusing the destination
  explicitly matters: a window attached to several contexts would make
  `focus-window` pick the most recently used one, not the destination.
- Bind to the free `Super+Ctrl+Shift+Next/Prior`; README key rows and the
  command list; facade exports.
- Tests in t/context.lisp § Commands: after the command, the destination
  is current, the window is focused there, and the source no longer holds
  it; at either end of the sequence, as for `move-to-next-context`.

## Outcome

- `carry-to-next-context` / `carry-to-previous-context`
  (`src/commands/commands.lisp`): `window-to-adjacent` with `carry-window`,
  which runs `move-window` then `focus-in-context` on the destination.
- `focus-in-context` was extracted from `focus-window`, which now calls it.
- Keys (user's choice): carry takes `Super+Shift+Next/Prior`, the default;
  `move-to-next/previous-context` moved to `Super+Ctrl+Shift+Next/Prior`.
  README key rows and command list updated; exported from both packages.
  The README attach row now says `Alt`, which resolves CHR-023.
- Tests: `t/context.lisp` § Commands (follow and focus; adjacent context
  chosen over the most recent one holding the window, which goes red when
  carry uses `focus-window`; no-op at either end and without a focus);
  the carry commands added to the property run's steps (`t/properties.lisp`).
- Gate: unit 6806/0, integration 967/0, lint 0 warnings.
