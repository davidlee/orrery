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
