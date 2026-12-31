# IMP-275: Show the context's name on screen when the current context changes, as an option

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## As built (agreed 2026-12-31)

- Option: `*show-context-name*`, `nil` by default.
- Trigger: a state subscriber that `start` adds (`context-name-subscriber`), so one
  place covers every route to a context: keys, picker, bar, project visit. A first
  state and an undone command show nothing.
- Text: the context's name, else its 1-based position, as the bar has it. Both use
  `context-label`.
- Display: noctalia's on-screen display (`noctalia msg osd-show`), and orrery's own
  message when noctalia cannot show it. `show-to-user` holds that rule for this and
  for `report-to-user`.

The first sketch used orrery's own message alone, to avoid a stack of
notifications. The user asked for noctalia, for a consistent look. The on-screen
display replaces its content in place, so nothing stacks.

Limits: noctalia sets how long its display stays. Each switch starts one short
process. In the fallback, the name replaces any other orrery message on screen.

Checked by the user on the real display, 2026-12-31: works as expected.
