# IMP-213: Picker stays open on a refusal and shows the reason in the panel

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Observed (2026-12-21, SL-045's picker hand check)

Sending part of a floating container to a new pad was refused correctly, but the
user saw nothing: the only sign is a noctalia notification, and a shown pad's
windows covered it. They had looked for the reason in the picker.

`choose` in `contrib/noctalia/picker/pick.luau` starts the command and calls
`panel.close()` at once, before orrery answers.

## Sketch

- Close the panel when the command succeeds (exit 0). On a failure keep it open,
  with the message where a malformed request already shows its problem
  (`problem`), and the query and selected row as they were.
- One path for every kind that runs a command on Enter or Shift+Enter, not only
  `send`.
- To settle: whether the panel, which holds the keyboard exclusively, may stay open while
  the command runs. A carry moves the keyboard; the panel must not take it back or
  delay it. If it may not, reopen on failure instead.
- To settle: whether a failure still also raises the notification.
