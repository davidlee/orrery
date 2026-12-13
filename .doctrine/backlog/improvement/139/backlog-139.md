# IMP-139: picker ergonomics: noctalia and beyond

The attach picker is super important.

Let's make it awesome.

Small ideas:

- when you attempt to attach a window that already exists in the current view (context, etc), don't silently refuse - instead, focus the existing window. That lets you easily swap it with Super+Shift+Tab for ex.
- Detach selection: an indirect helper


Big ideas:

- the actual picker needs to be pimped the fuck out. Chiefly, it'd be great to have a preview of the window as last / currently drawn - need to check what River can do for us here.
- more generally, it's probably worth probing how custom noctalia's thingo can get, and what we need to do to feed it appropriately. It should show as much data as we can get our hands on, as visually as possible.
- consider a custom noctalia plugin / chrome. Luau looks pretty decent
- noctalia bar widget: orphan tracker (count; mouse over for list; click to attach)

## Findings: how far noctalia's picker can be pushed without a fork (2026-12-13)

Read from `~/.local/src/noctalia` v5.2.1 and checked against the source.
Extensions are trusted Luau plugins (`plugin.toml` + `.luau`); there is no
QML. The options, best first:

| option | rows | selection returned to orrery | theme |
|---|---|---|---|
| plugin `[[panel]]` as a custom picker | anything `ui.*` draws: rows, columns, `ui.image` thumbnails from local files, `ui.input` | no return channel: the plugin runs the orrery command itself | palette roles, automatic |
| `noctalia dmenu` (today's picker) | title + subtitle (split on a tab), fixed `terminal` glyph; no icon, image, columns or actions (`src/launcher/dmenu_stdin_provider.cpp`) | stdout + exit status | automatic |
| plugin `[[launcher_provider]]` | adds glyph, icon, badge, category to the launcher's fixed row template; no image or preview | `onActivate` in the plugin | automatic |
| launcher config (`layout`, `width`, `compact`, …) | global, not per row | as above | automatic |
| upstream change | `LauncherResult.iconPath` exists internally but is not exposed (`src/launcher/launcher_provider.h`); a structured picker IPC would need upstream work | — | — |

A window preview needs a captured image file that `ui.image` can read.
noctalia's `window-switcher` already shows snapshots, but it takes no entries
and returns nothing. The key-help panel (IDE-029) uses the same plugin
mechanism.

## Closer look: a plugin panel as the picker (2026-12-13, noctalia v5.7.0)

Read from a clone of upstream v5.7.0 at `~/.local/src/noctalia-v5.7.0`, which
also holds the official and community plugins under `.plugins-*`. The earlier
findings above came from an older checkout (v5.2.1+131). Claims marked
*checked* were checked against the docs or code.

**A panel can do everything a keyboard picker needs:**

- `ui.input` with `focus`, `onChange`, `onSubmit` (*checked*);
- `noctalia.fuzzyScore(pattern, text)`, noctalia's own fuzzy matcher (*checked*);
- `capture_keys` sends chosen chords (up, down, enter, ctrl+…) to `onKey`
  while a focused input keeps the printable keys. Escape always dismisses the
  panel and can't be captured (*checked*);
- `keyboard_focus = "exclusive"`: the built-in launcher uses the same mode
  (`launcher_panel.h:68`, *checked*), and `noctalia dmenu` already works under
  orrery. Inferred from that: a plugin panel will get the keyboard too;
- data: `noctalia.runAsync(argv, cb)` captures stdout, and
  `noctalia.json.decode` parses it (*checked*). The plugin can run
  `orrery --json windows` itself;
- rows: `ui.row`, `ui.column`, `ui.label`, `ui.image`; app icons via
  `noctalia.appIconPath(appId)` (*checked*); `ui.scroll` + `revealKey` keeps
  the selection in view. There is no virtualised list, but about 200 rows is
  fine; procmon and emoji-picker cap the rows they render;
- theme: palette role tokens (`primary`, `surface_container`, …). No launcher
  row component is exposed, so the look is rebuilt from these primitives;
- dev loop: a plugin source `path` (`noctalia msg plugins source add …`);
  `.luau` edits reload live; `noctalia.log`. Plugin API 3–60.

**The selection can't go back to a blocking caller.** `panel-open` returns
`ok` at once. A FIFO shim is possible, but on Escape it needs `onClose` to
release the caller, and whether a process started from `onClose` survives
the runtime teardown is not known.

**Prior art:** `.plugins-community/emoji-picker` (input, `onKey` selection,
`revealKey`, render cap), `procmon` (smallest complete filter + cursor
pattern), `file-search` (heavyweight; shells out to fzf). The
`launcher_provider` alternative keeps the real launcher's look and keys
(`noctalia msg panel-open launcher "/prefix …"` seeds it), but its rows are
fixed: no preview pane, columns or custom layout.
