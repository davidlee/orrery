# IMP-254: Picker: a cancel command in the request, run when the panel closes with nothing picked

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

A script that opens the picker and waits for the answer can't tell that the user
pressed Escape: `panel-open` returns at once, and the panel runs a command only
for a pick.

**Wanted by** IDE-030's `~/.config/orrery/bin/share-chooser`, which must end when
the panel closes because xdg-desktop-portal-wlr blocks on it. It works around the
gap: it asks for `refresh: 1` and takes 4 s without a run of its source as a
cancel. That costs a delay after Escape and a process each second.

**Sketch.** An optional `cancel` argv in the request, checked as `delete` is
(`lib/request.luau`), and run from `onClose` when nothing was picked. noctalia's
docs say a panel's runtime outlives its close, and that `runAsync` without a
callback starts a detached process (`docs/user/plugins/development/entries.mdx`,
`runtime-api.mdx`, v5.7.0; read, not tried). This answers the doubt recorded in
IMP-139 about a process started from `onClose`.

Then `share-chooser` drops `refresh`, `SILENCE_S` and its `alive` file.
