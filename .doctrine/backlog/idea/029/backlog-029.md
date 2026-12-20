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

## Prototype: a `keys` panel in `orrery/picker` (2026-12-13)

The user chose a panel, not a `[[layer]]`. orrery opens and closes a panel
itself with `noctalia msg`. A layer can be shown only by its own plugin, so it
would need a relay service. Revisit the layer if the panel's pointer area
gets in the way: a layer can be `click_through` and on the `focused` output.

In the user's config, outside the repo:

| file | what |
|---|---|
| `~/.config/orrery/noctalia/picker/plugin.toml` | a second `[[panel]]`, `keys`: `keyboard_focus = "none"`, `dismiss_on_outside_click = false`, `height = "content"`, `position = "bottom_center"`, 960 px wide |
| `~/.config/orrery/noctalia/picker/keys.luau` | the panel, about 60 lines: a header (name, exit rule, cancel keys) and one row per target (keys, command, summary) in fixed-width columns |
| `~/.config/orrery/init.lisp` | `*key-help-modes*`, `key-help-json`, `show-key-help`, and the wraps on `enter-mode` and `leave-mode` |

**Contract.** The panel context is `{"name", "exit", "binds": [{"keys",
"command", "summary"}], "cancel"}`. Binds group the keys by target, in the
order first bound. The summary is the docstring's first sentence on one line.
A lambda target has no command, and the panel shows `λ`. `cancel` lists
`*cancel-keys*` when the keymap injects them.

**Hook.** orrery has no mode-change hook, so the config wraps `enter-mode` and
`leave-mode` with `sb-int:encapsulate`. After the outermost change, the panel
shows the seat's mode if it is in `*key-help-modes*`, and closes otherwise.
The panel is only messaged when the shown mode changes. The `leave-mode` that
`enter-mode` nests is not synced alone, so a mode-to-mode switch sends one
`panel-open`, not a close then an open. `*key-help-modes*` defaults to
`resize-mode`, `shape-mode`, `selection-mode` and `shell-mode`. The switcher and
passthrough modes stay out.

**noctalia findings.**

- `panel-open` on an open panel replaces its context in place; no close is
  needed between modes.
- A `ui.label`'s `width` is ignored in a row. A `ui.row({ width = px }, {
  label })` holds it. This is likely the fix for IMP-139's badge column too.

**Verified.**

- In SBCL (the system plus this config section, without starting orrery),
  `key-help-json` for all four modes is valid JSON (`jq`). resize-mode has 17
  binds, shell-mode 11, and shell-mode's grouped keys (`Super+c`, `c`) share
  a row.
- With `show-key-help` swapped for a recorder, on a bare seat: enter
  resize-mode, enter shape-mode, leave gave exactly three syncs
  (`RESIZE-MODE SHAPE-MODE *ROOT-KEYMAP*`).
- The panel, opened by hand with the real resize-mode JSON, showed aligned
  columns (screenshot). `panel-close` closed it. Opening it with a second
  mode replaced the first.
- `luau-analyze` is clean apart from noctalia's globals.
- Not yet run in the live session: it goes live once the user evaluates the
  config section in SLY. Untested: whether the terminal keeps keyboard focus
  while the panel is up (documented for `none`), and whether the panel takes
  the pointer over its area.

**Gaps it marks.**

- A mode-change hook (an extension point) in place of the two wraps.
- `json-object` is reached in `orrery.model`. This is the same gap as IMP-139's
  request JSON: a JSON writer the config can use.
- Each change spawns a `noctalia msg`. Two in quick succession may arrive out
  of order; IMP-008's feed would remove the race.
- `defkeymap` takes no docstring, so the header has no description of the
  mode.
- A query (`orrery --json keymap NAME`) would serve this JSON to any client
  (IMP-083).

### Mode docs in the header (2026-12-13)

At the user's request, the config gives the four modes one-line docs with
`(setf (documentation 'MODE 'variable) …)`, since `defkeymap` takes no
docstring. `key-help-json` sends them as `doc`, and the panel shows the doc in
its header row, after the exit rule. The keys column is now 300 px, so that
shape-mode's four-key groups fit. Checked: all four docs in the JSON (SBCL,
`jq`), and shape-mode's header in a screenshot.

The user looked at selection-mode (Super+/): its rule keys are lambdas, so the
panel shows `λ` with no summary. SBCL keeps no source form or useful name for
them (`function-lambda-expression` gives NIL). The user chose to leave it;
IMP-019 (targets that carry arguments) is the real fix, and this is its third
trigger.

## Prototype: calls, and `Super+o` (2026-12-20)

In the user's config, after IMP-019:

- `layout-rule-mode` (`Super+o`) has the panel too.
- A bind to a call is named with its arguments, `apply-rule tabbed`
  (`key-help-name`, over `target-call`). A function still shows as λ.
- Binds in one mode that differ only in their command's arguments get no summary,
  since the docstring would repeat on each row. The alternative, not taken, is a
  description per argument, such as one per rule.

Not yet seen on screen: whether the 170 px command column fits
`apply-rule master-stack`.

## Direction (the user, 2026-12-20)

This panel is to be extracted from the config into a core plugin, and there should
arguably be a CLI version too. IDE-038 extends it to the root keymap and records
the query both would read.

## Promoted (2026-12-20)

The panel ships as `mode` in the plugin `orrery/keys` (IMP-195), and the config's copy
is gone. Not carried over: the header's description for shipped modes (IMP-196).
