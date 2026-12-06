# IMP-073: Control socket: window geometry in the windows listing, so scripts can capture the focused window

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-06 from the user's umbriel binds (`Alt+Print` captures the
focused window). A capture tool needs the window's box in layout coordinates,
e.g. `grim -g "X,Y WxH"`. SL-011's `windows` reply carries `id`, `app_id`,
`title`, `focused`, `contexts`, but no geometry.

Add the box from the current plan (and the output it is on, once IMP-004 lands).
A window not shown in the current context has no box.
