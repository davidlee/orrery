# IMP-073: Control socket: window geometry in the windows listing, so scripts can capture the focused window

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Out of date in the text below:** field list stale — also carries identifier, client-reported width/height, minimised, attributes; those sizes are not layout geometry.


Raised 2026-12-06 from the user's umbriel binds (`Alt+Print` captures the
focused window). A capture tool needs the window's box in layout coordinates,
e.g. `grim -g "X,Y WxH"`. SL-011's `windows` reply carries `id`, `app_id`,
`title`, `focused`, `contexts`, but no geometry.

Add the box from the current plan (and the output it is on, once IMP-004 lands).
A window not shown in the current context has no box.
