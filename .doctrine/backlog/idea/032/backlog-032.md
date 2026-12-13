# IDE-032: noctalia bar widget: orphan tracker (count, list on hover, click to attach)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Split out of IMP-139 on 2026-12-13. The user's original idea there: "noctalia
bar widget: orphan tracker (count; mouse over for list; click to attach)".

An orphan is a window held by no context (`orrery orphans`, IMP-057).
Orphans are easy to lose: nothing on screen shows them.

**Shape.** A noctalia plugin bar widget, using the same plugin mechanism as
IMP-139's picker (`~/.config/orrery/noctalia/`):

- shows the number of orphans, hidden or dimmed at zero;
- hovering lists them (title, app id, icon);
- clicking attaches one to the current context. Or a click could open
  IMP-139's window picker on `orrery --json orphans`: the picker's request
  already takes any source.

**Open question:** how the count stays current. Polling `orrery --json orphans`
is simplest. A push from orrery would need an event stream the plugin can
subscribe to, and orrery has none yet. Related: IDE-012 (an orphan landing
context, which would make orphans rarer).
