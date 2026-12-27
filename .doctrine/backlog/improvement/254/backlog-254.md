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

## Built (2026-12-27)

- `cancel` is a rows-only argv; another kind that carries it is refused.
  `lib/flow.luau`'s close event returns it as a run effect from any mode but
  `finished`, so the decision is pure and tested there.
- `pick.luau`'s `onOpen` closes the old flow first. noctalia calls `onOpen` with no
  `onClose` when an open panel is opened again (v5.7.0 `panel_manager.cpp`,
  `panelOpen`), so a second request would otherwise lose the first one's cancel.
- **Changed from the sketch:** `share-chooser` keeps `refresh`, `SILENCE_S` and
  `alive` as a backstop. No cancel comes if noctalia stops or the plugin reloads,
  and a chooser that never ends stalls xdg-desktop-portal-wlr. The usual cancel no
  longer waits for it. The script already sends `cancel`; the deployed picker
  ignores the unknown field, so Escape stays slow until the next promote.

**Verified:** the Luau tests, the full gate, and `pick.luau` driven through SL-042's
noctalia stubs (Escape before and after the rows load, a second close, Enter, a
second request, another kind taking the panel). Without the `onOpen` line the last
two fail.

**Left:** Escape in a live noctalia, after the promote. That noctalia runs a command
started from `onClose` is from its docs and source, not yet seen.
