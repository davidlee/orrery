# IMP-275: Show the context's name on screen when the current context changes, as an option

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Sketch (proposed, not yet agreed)

- Option: `*context-message-seconds*`, `nil` (off, the default) or how long the
  name stays on screen.
- Trigger: a state subscriber (`add-state-subscriber`) that shows a message when
  `context-switched-events` is not empty. One place covers every route to a
  context: keys, picker, bar, project visit. An undone command shows nothing, and
  neither does startup, whose first publish has no old state.
- Text: the context's name, else its 1-based position, as the bar has it
  (`desired-workspaces`).
- Display: always orrery's own message (`show-message`), not `report-to-user`.
  It appears at the next render, and each switch replaces the last one's text.
  Noctalia would cost a process per switch, and `report-to-user` also writes each
  message to stderr.
- Known limit: a switch replaces any other orrery message on screen, such as
  "Lock unconfirmed".
