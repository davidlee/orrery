# orrery's noctalia plugins

Two plugins, each enabled on its own:

- `picker` (id `orrery/picker`): keyboard pickers for windows, contexts and the
  tree.
- `keys` (id `orrery/keys`): [key help](#key-help), the keys of the mode you're
  in, or of the root keymap.

## The picker

`picker` (id `orrery/picker`) is a keyboard picker over orrery's JSON queries.
It has five kinds:

- **window**: attach a window to the current context, or focus it there if the
  context already holds it.
- **context**: switch context. Tab cycles views; the recent view preselects the
  context used before the current one. Type a name no context has, and a last
  row makes a context of it.
- **send**: send the selection (the run, else the outlined container, else the
  focused window) to a context or a pad. The contexts come first, then the
  pads; the current context is greyed. Enter sends it and you stay;
  Shift+Enter carries it and you follow. A pad takes the focused window only,
  floating, and carrying it shows the pad. A name nothing has adds rows that
  make a context or a pad of it.
- **embed**: show a named context in the current one, as one tile. One embedded there
  already is greyed and can't be chosen.
- **tree**: focus a window in the current context's tree; Delete detaches it.

In the kinds that list contexts (context, send, embed), Ctrl+R renames the
selected context: type the name in place of the query and press Enter. Escape
closes the panel. A line under the list says each kind's keys.

Minimised and orphaned windows are marked. Each kind can show a preview of the
selected item beside the list: a window's capture, or the windows of a context
or container composed over the wallpaper.

## Install, from a checkout

```sh
noctalia msg plugins source add orrery path <checkout>/contrib/noctalia
noctalia msg plugins enable orrery/picker
noctalia msg plugins enable orrery/keys
```

Both run `orrery` from noctalia's own PATH. So do the picker's `preview` script
with `grim`, `magick`, `jq` and `noctalia`, and the key help's `follow` script
with `socat`.

## Install, from the flake

The flake output `packages.<system>.noctalia-plugins` (flake
`github:davidlee/orrery`) is a copy of `contrib/noctalia` whose
`picker/preview` is wrapped with grim, ImageMagick and jq on its PATH, and whose
`keys/follow` with socat. The wrappers prefix PATH and keep the inherited one, so
`noctalia` still resolves. Pin its store path as a read-only path source in noctalia's
`config.toml`, and enable the plugins, for example:

```toml
[plugins]
enabled = ["orrery/picker", "orrery/keys"]

[[plugins.source]]
name     = "orrery"
kind     = "path"
location = "/nix/store/…-orrery-noctalia-plugins"  # the package's store path
enabled  = true
```

In Nix, the location is `"${orrery.packages.${system}.noctalia-plugins}"`,
where `orrery` is an orrery flake input. The package does not carry `orrery`
itself: the plugins run the `orrery` on noctalia's PATH (`packages.orrery-cli`
from the flake is one), so they talk to the one orrery the session
runs.

## Binding the picker

orrery ships all five pickers as commands, with a preview:

| command | default key |
|---|---|
| `pick-window-panel` | none; Super+v (`paste-windows`) opens it when no window has been copied |
| `pick-context-panel` | Super+j |
| `pick-send-panel` | Super+Shift+j |
| `pick-embed-panel` | Super+Alt+v |
| `pick-tree-panel` | Super+Shift+t |

To give the first a key of its own:

```lisp
(orrery:bind "Super+a" 'orrery:pick-window-panel)
```

All five without a preview are shell lines:

```sh
noctalia msg panel-open orrery/picker:pick '{"kind":"window"}'
noctalia msg panel-open orrery/picker:pick '{"kind":"context"}'
noctalia msg panel-open orrery/picker:pick '{"kind":"send"}'
noctalia msg panel-open orrery/picker:pick '{"kind":"embed"}'
noctalia msg panel-open orrery/picker:pick '{"kind":"tree"}'
```

`"preview": true` belongs on the `pick-preview` panel, and a request without
it on `pick`. A panel script is not told which panel opened it: noctalia passes
only the request. A mismatched pair draws an image wider than `pick`, or leaves
`pick-preview` half empty.

## The picker's request

A request needs only `{"kind": …}`. It may override the kind's `prompt` (a
string), `source`, `action` and `delete` (each an array of strings, an argv),
and `preview` (a boolean). The action runs with the chosen item's `@id`
appended, or the name typed on a row that makes a context; what it prints to stderr, such as orrery's refusal, is shown as a
notification. A malformed request shows its problem in the panel and runs nothing.

| kind | prompt | source | action (Enter) | delete |
|---|---|---|---|---|
| `window` | Attach a window | `orrery --json windows` | `orrery attach-window` | — |
| `context` | Switch context | `orrery --json contexts` | `orrery switch-context` | — |
| `send` | Send to context | `orrery --json contexts`, then `orrery --json pads` | its own: `move-to-context`, `carry-to-context`, `send-to-pad`, `show-pad` (not the action) | — |
| `embed` | Embed a context | `orrery --json contexts` | `orrery embed-context` | — |
| `tree` | Focus a window | `orrery --json tree` | `orrery focus-window` | `orrery detach-window` |

## Key help

While a mode is up, a panel at the bottom of the screen lists its keys, what each
runs and a summary. It closes when the mode ends.

`Super+Shift+slash` shows every key bound at root instead, in columns under their
headings. The next key closes it and does nothing else. Keys that differ only in a
side or a number share a row, such as `Super+1–9`. A key with no heading is under
"Other": `bind` takes a [`:heading`](../../docs/keys.md#binding-keys).

Both panels read the live keymaps, so they show your own binds. They need no
binding and take no keyboard focus.

One setting, `quiet_modes`, lists the modes that show no panel, by name. By
default those are the switcher, reach and passthrough. Setting it replaces the list:

```toml
[plugin_settings."orrery/keys"]
quiet_modes = ["*switcher-keymap*", "*reach-keymap*", "*passthrough-keymap*", "split-mode"]
```

The `follow` script listens to orrery's
[`keymap` event](../../docs/control-socket.md#the-events), and connects again when
orrery restarts. It finds the socket as the CLI does, from `ORRERY_SOCKET` or
`WAYLAND_DISPLAY`.

## Dependencies

- **noctalia v5.7.0 or later** (plugin API 57): both plugins. The picker was
  tested with v5.7.0, the key help with v5.8.0.
- **grim, ImageMagick (`magick`), jq**: the preview only. Without them the
  preview pane shows no image and the picker still works.
- **socat**: the key help only. Without it no panel opens.
- **`orrery` on noctalia's PATH**: without it the picker lists nothing, and no key
  help opens. A
  checkout's `bin/orrery` needs jq and socat on that PATH too; the flake's
  `orrery-cli` carries its own.

## What they read

The picker reads orrery's `windows`, `contexts`, `tree` and `plan` queries, and the
key help its `keymap` query and event (see
[docs/control-socket.md](../../docs/control-socket.md)). Their fields are
provisional (REQ-046) and may change with orrery, so update the plugins
with orrery.

The picker's `preview` takes `preview window IDENTIFIER WIDTH HEIGHT OUT` and
`preview box CONTEXT [CONTAINER] OUT`. `PREVIEW_PLAN` and `PREVIEW_WINDOWS`
stand in for the replies when trying it.

## Tests

The pure modules under each plugin's `lib` are tested with the `luau` CLI by the
`luau-test` recipe in `justfile`, which `just gate` includes.
