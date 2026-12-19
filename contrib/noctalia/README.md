# orrery's noctalia plugins

## What it is

`picker` (id `orrery/picker`) is a keyboard picker over orrery's JSON queries.
It has three kinds:

- **window**: attach a window to the current context, or focus it there if the
  context already holds it.
- **context**: switch context. Tab cycles views; the recent view preselects the
  context used before the current one.
- **tree**: focus a window in the current context's tree; Delete detaches it.

Minimised and orphaned windows are marked. Each kind can show a preview of the
selected item beside the list: a window's capture, or the windows of a context
or container composed over the wallpaper.

## Install, from a checkout

```sh
noctalia msg plugins source add orrery path <checkout>/contrib/noctalia
noctalia msg plugins enable orrery/picker
```

The panel then runs `orrery`, and its `preview` script `grim`, `magick`, `jq`
and `noctalia`, from noctalia's own PATH.

## Install, from the flake

The flake output `packages.<system>.noctalia-plugins` (flake
`github:davidlee/orrery`) is a copy of `contrib/noctalia` whose
`picker/preview` is wrapped with grim, ImageMagick and jq on its PATH. The
wrapper prefixes PATH and keeps the inherited one, so `noctalia` still
resolves. Pin its store path as a read-only path source in noctalia's
`config.toml`, and enable the plugin, for example:

```toml
[plugins]
enabled = ["orrery/picker"]

[[plugins.source]]
name     = "orrery"
kind     = "path"
location = "/nix/store/…-orrery-noctalia-plugins"  # the package's store path
enabled  = true
```

In Nix, the location is `"${orrery.packages.${system}.noctalia-plugins}"`,
where `orrery` is an orrery flake input. The package does not carry `orrery`
itself: the picker runs the `orrery` on noctalia's PATH (`packages.orrery-cli`
from the flake is one), so the panel and preview talk to the one orrery the
session runs.

## Bindings

orrery ships no default binding. Each picker is one line in
`define-shell-commands`, an orrery macro that takes `(NAME COMMAND-LINE
DOCSTRING)` and defines a command that spawns the line, then a key bound to it
with `orrery:bind`. All three kinds with a preview:

```lisp
(orrery:define-shell-commands
  (pick-window-panel "noctalia msg panel-open orrery/picker:pick-preview '{\"kind\":\"window\",\"preview\":true}'"
                     "Pick a window to attach to the current context, or focus it there.")
  (pick-context-panel "noctalia msg panel-open orrery/picker:pick-preview '{\"kind\":\"context\",\"preview\":true}'"
                      "Pick a context to switch to.")
  (pick-tree-panel "noctalia msg panel-open orrery/picker:pick-preview '{\"kind\":\"tree\",\"preview\":true}'"
                   "Pick a window in the current context's tree to focus."))
(orrery:bind "Super+a" 'pick-window-panel)
```

The same three without a preview are shell lines:

```sh
noctalia msg panel-open orrery/picker:pick '{"kind":"window"}'
noctalia msg panel-open orrery/picker:pick '{"kind":"context"}'
noctalia msg panel-open orrery/picker:pick '{"kind":"tree"}'
```

`"preview": true` belongs on the `pick-preview` panel, and a request without
it on `pick`. A panel script is not told which panel opened it: noctalia passes
only the request. A mismatched pair draws an image wider than `pick`, or leaves
`pick-preview` half empty.

## The request

A request needs only `{"kind": …}`. It may override the kind's `prompt` (a
string), `source`, `action` and `delete` (each an array of strings, an argv),
and `preview` (a boolean). The action runs with the chosen item's `@id`
appended. A malformed request shows its problem in the panel and runs nothing.

| kind | prompt | source | action (Enter) | delete |
|---|---|---|---|---|
| `window` | Attach a window | `orrery --json windows` | `orrery attach-window` | — |
| `context` | Switch context | `orrery --json contexts` | `orrery switch-context` | — |
| `tree` | Focus a window | `orrery --json tree` | `orrery focus-window` | `orrery detach-window` |

## Dependencies

- **noctalia v5.7.0 or later** (plugin API 57): the picker itself. v5.7.0 is
  the version it was tested with.
- **grim, ImageMagick (`magick`), jq**: the preview only. Without them the
  preview pane shows no image and the picker still works.
- **`orrery` on noctalia's PATH**: without it the picker lists nothing. A
  checkout's `bin/orrery` needs jq and socat on that PATH too; the flake's
  `orrery-cli` carries its own.

## What it reads

The plugin reads orrery's `windows`, `contexts`, `tree` and `plan` queries (see
[docs/control-socket.md](../../docs/control-socket.md)). Their fields are
provisional (REQ-046) and may change with orrery, so update the plugin with
orrery.

`preview` takes `preview window IDENTIFIER WIDTH HEIGHT OUT` and
`preview box CONTEXT [CONTAINER] OUT`. `PREVIEW_PLAN` and `PREVIEW_WINDOWS`
stand in for the replies when trying it.

## Tests

The pure modules under `picker/lib` are tested with the `luau` CLI by the
`luau-test` recipe in `justfile`, which `just gate` includes.
