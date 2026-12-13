# IDE-029: Key help for a modal keymap, shown in a noctalia panel

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Idea

As an option, show a floating help panel while a modal keymap (a `defkeymap`
with `:exit`, e.g. `resize-mode`, `selection-mode`) is active. It lists each
bind, the command it runs and that command's docstring, the exit keys, and the
keymap's name, mode (`:sticky`, `:eat`, `:cancel`) and docstring. orrery opens
it on entering the keymap, updates it, and closes it on leaving. The panel must
not take keyboard focus: orrery keeps handling the keys.

Noctalia draws it, so it follows the shell's theme. IDE-001's WM-drawn "which
keys are bound here" overlay is the alternative, at the cost of drawing it
ourselves.

## Does noctalia cover it? Yes, through a plugin panel (2026-12-13)

Read from `~/.local/src/noctalia` (v5.2.1: native C++, Wayland, OpenGL ES;
extensions are trusted Luau plugins). Checked against the source and docs.

| need | mechanism | source |
|---|---|---|
| never takes keyboard focus | `[[panel]]` with `keyboard_focus = "none"` (needs `dismiss_on_outside_click = false`) | `docs/user/plugins/development/declarative-ui.mdx` § Keyboard focus |
| stays up beside other panels | `persistent = true`; always floating; `position` applies | same, § Persistent panels |
| above fullscreen windows | `layer = "overlay"` | same, § Layer |
| open with data | `noctalia msg panel-open <author/plugin:panel> '<json>'`; the context reaches `onOpen` | `docs/user/ipc/surfaces.mdx` |
| update while open | `noctalia msg plugin <author/plugin:panel> all <event> '<json>'` → `onIpc` | `docs/user/ipc/plugins.mdx` |
| close | `noctalia msg panel-close <id>` | `docs/user/ipc/surfaces.mdx` |
| theme | `ui.*` colours take palette roles (`primary`, `primary/0.6`); `noctalia.getColor`, `loadFont` | `declarative-ui.mdx`, `runtime-api.mdx` |

Limits:

- An `onIpc` update before the first open fails (`MissingHost`,
  `src/shell/panel/plugin_panel.cpp` `dispatchIpc`). Open with `panel-open`
  and its context first.
- IPC commands are capped at 64 KiB (`src/ipc/ipc_service.cpp`), which is
  ample for a keymap.
- Placement is a fixed anchor from the manifest or user settings, not set per
  open.
- Not observed: pointer input over the panel's area is probably taken by the
  panel (it has an input region). Keyboard behaviour is documented, not tried.
- Each mode change spawns a `noctalia msg` process; IMP-008's state-change
  feed would let the plugin subscribe instead.

## Shape

- orrery side: a hook on entering and leaving a modal keymap that emits the
  keymap description as JSON. DEC-004 keeps targets named, so binds resolve to
  command names and docstrings. A query (`orrery --json keymap NAME`) would
  serve this and IMP-083's discoverability work alike.
- noctalia side: one plugin, with a `[[panel]]` entry for key help. IDE-026's
  bar widget and IMP-139's picker could later be entries in the same plugin.
- Prototype in config first: the hook may be a config reach (`orrery::…`),
  which marks a missing extension point.

## Related

- IDE-001: the WM-drawn alternative (the key-help overlay).
- IMP-139: picker ergonomics; the same noctalia findings apply.
- IDE-026: noctalia bar plugin; the same plugin could hold both.
- IMP-083: command discoverability (`orrery help`).
- IMP-008: the state-change feed.

## Note (2026-12-13): noctalia v5.7.0 has `[[layer]]` entries

A plugin-owned layer-shell surface, "shown and hidden by id"
(`docs/user/plugins/development/manifest.mdx`, v5.7.0). It may fit key help
better than a persistent panel. Check its keyboard interactivity and
placement options before choosing. The IMP-139 prototype (`orrery/picker`)
is the natural home for this entry.
