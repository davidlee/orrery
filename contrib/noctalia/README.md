# orrery's noctalia plugins

Two plugins, each enabled on its own:

- `picker` (id `orrery/picker`): keyboard pickers for windows, contexts and the
  tree.
- `keys` (id `orrery/keys`): [key help](#key-help), the keys of the mode you're
  in, or of the root keymap, and a [bar widget](#the-bar-widget): the focused layout's
  icon, or a badge in passthrough.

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
  Shift+Enter carries it and you follow. A pad takes the selection as one
  float, and carrying it shows the pad. A name nothing has adds rows that
  make a context or a pad of it.
- **embed**: show a named context in the current one, as one tile. One embedded there
  already is greyed and can't be chosen.
- **tree**: focus a window in the current context's tree; Delete detaches it. An embed's
  windows are listed under its name: Enter focuses one where it shows, and Delete detaches
  it from the context the embed shows.

In the kinds that list contexts (context, send, embed), Ctrl+R renames the
selected context: type the name in place of the query and press Enter. Escape
closes the panel. A line under the list says each kind's keys.

Minimised and orphaned windows are marked. Each kind can show a preview of the
selected item beside the list: a window's capture, or the windows of a context
or container composed over the wallpaper.

## Install, from a package

The Arch and Nix packages of orrery have the plugins in `/usr/share/orrery/noctalia`, which on
NixOS is [`/run/current-system/sw/share/orrery/noctalia`](../../README.md#nixos). Tell noctalia
once, while it runs:

```sh
noctalia msg plugins source add orrery path /usr/share/orrery/noctalia
noctalia msg plugins enable orrery/picker
noctalia msg plugins enable orrery/keys
```

Super+Shift+slash then shows the keys, and Super+j picks a context. On Arch the picker's
previews also need `grim` and `imagemagick`. An upgrade of orrery upgrades the plugins with
it.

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

This is for a checkout's session, without the orrery package. The flake output `packages.<system>.noctalia-plugins` (flake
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
(orrery:bind "Super+y" 'orrery:pick-window-panel)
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

A request for the five kinds above needs only `{"kind": …}`. It may override the kind's `prompt` (a
string), `source`, `action` and `delete` (each an array of strings, an argv),
and `preview` (a boolean). The action runs with the chosen item's `@id`
appended, or the name typed on a row that makes a context (the [rows kind](#the-rows-kind)
appends the row's id as it is, without the `@`); what it prints to stderr, such as orrery's refusal, is shown as a
notification. A malformed request shows its problem in the panel and runs nothing.

| kind | prompt | source | action (Enter) | delete |
|---|---|---|---|---|
| `window` | Attach a window | `orrery --json windows` | `orrery attach-window` | — |
| `context` | Switch context | `orrery --json contexts` | `orrery switch-context` | — |
| `send` | Send to context | `orrery --json contexts`, then `orrery --json pads` | its own: `move-to-context`, `carry-to-context`, `send-to-pad`, `carry-to-pad` (not the action) | — |
| `embed` | Embed a context | `orrery --json contexts` | `orrery embed-context` | — |
| `tree` | Focus a window | `orrery --json tree` | `orrery focus-window` | `orrery detach-window` |

## The rows kind

`{"kind": "rows"}` lists the rows any command prints and acts on them, so the
content lives in your config, not in orrery. Only `prompt` has a default
("Pick"): a rows request names at least `source` and `action`. Each argv field
is an array of strings.

| field | meaning |
|---|---|
| `prompt` | the header; default "Pick" |
| `source` | prints a JSON array of rows. Run with the `arg` of every flag that is on appended |
| `querySource` | Set true on simple rows to append the query as one argument (empty on open). The source filters and orders results. Incompatible with flags, refresh, paging, deletion and action menus. |
| `alternate` | Optional new-window command on direct rows. Shift+Enter appends the selected id. |
| `paged` | optional boolean, default false. List a large source via page files (see below) |
| `action` | run with the row's id appended, and the action's id after it when `actions` is set |
| `actions` | optional. Run with the row's id appended; prints rows, one per action (`id` the action's id, `title` its label) |
| `delete` | optional. Run with the row's id on Delete; the panel stays open and lists again |
| `cancel` | optional. Run as it stands when the panel closes with nothing picked (Escape, a click outside, or another request taking the panel), so a script can wait for the answer |
| `flags` | optional. `{"key", "arg", "label", "on"?}`: the chord (`ctrl+h` or `ctrl+o`) toggles `arg`, which is added to `source`. On when `on` is true, else off at each open; the hint line marks those on |
| `refresh` | optional. A whole number of seconds, 1 or more: reruns the source and refreshes any selected-row preview that often while the list shows |
| `preview` | optional argv. Open `pick-preview`; the command receives the selected row's id and prints a preview object |

The id goes on as the row gives it, not as `@id`. A request breaks the rules,
and is refused with a problem naming the field, when an argv is not a non-empty
array of strings whose first element is non-empty and which holds no NUL byte;
when a flag lacks a part, repeats a key or names a key other than the two
chords; when `paged` is not a boolean; or when `refresh` is not a whole number of 1 or more. The same checks
apply to the other kinds' argvs.

A script that waits on `action` and `cancel` needs a time limit too: neither runs
when the request is refused, noctalia stops, or the plugin reloads.

### A row preview

Open the wide `orrery/picker:pick-preview` panel with a rows request such as
`"preview": ["my-preview"]`. The picker adds the selected row's id as one
argument when the selection settles. The command prints a JSON object with one
or more of these fields:

- `"capture": ["window", IDENTIFIER, WIDTH, HEIGHT]` or
  `["box", CONTEXT, CONTAINER?]`: run the existing capture helper with an
  output path supplied by the picker. All arguments are strings.
- `"image": PATH`: an existing source-owned image (use a new path when
  replacing its contents, as Noctalia caches by path).
- `"text": TEXT`: plain monospace text, or a fallback if capture fails.

Capture takes precedence over image and text. Ctrl+T prefers the text instead,
for every row whose preview has some; the choice holds until it is pressed
again or the plugin reloads, and the hint line marks it. Each preview follows the row
selection, and a pending reply is ignored when the user moves away or closes
the panel.

### A row

A source (or `actions`) prints a JSON array of objects:

| field | |
|---|---|
| `id` | required: a non-empty string, unique in its list. Handed to the argvs raw; the selection is kept by it |
| `title` | the main text; default `id` |
| `subtitle` | a second line |
| `mark` | a glyph drawn first on the row: a [Tabler icon](https://tabler.io/icons) name such as `bell-ringing`, or a codepoint as `U+F123`. Any other text, an emoji included, draws noctalia's missing-glyph skull. Default `note` |
| `tag` | a short label on the right |
| `match` | the text the query matches; default the title, subtitle and tag |
| `inactive` | shown, not pickable |

Other fields are ignored. A row whose `id` is missing, not a string, empty,
holds a NUL byte or repeats an earlier one is shown inactive, tagged "bad id" or
"duplicate id". The output must start with `[`: `{}` and `null` are problems,
`[]` is an empty list. A `null` between rows shows as a bad row, but a `null`
after the last row, or a list of only `null`s, cannot be seen once decoded and
is dropped.

### Keys

| where | key | does |
|---|---|---|
| list | Enter | runs the row's first action (from `actions`), or `action` alone without `actions`, and closes; with no action to run it says so and stays |
| list | Tab | opens the row's action list (needs `actions`) |
| list | Delete | runs `delete` |
| list | a flag's chord | toggles the flag and lists again, keeping the query and the selection |
| list, action list | Ctrl+T | with a `preview`: prefers its text to its image, or stops doing so |
| action list | Enter | runs the chosen action and closes |
| action list | Tab, Shift+Tab | back to the list, with its query and selection |

In the action list the query filters the actions, and flags and Delete do
nothing. Enter, Tab and Delete need an active selected row. A held key never
toggles a flag or the preview's form, nor repeats Enter, Tab or Delete. While Enter looks up the
actions, or a Delete runs, the input and the clicks are off; Escape still
closes. The actions are fetched again on every Tab and Enter, never cached. A
refresh keeps the query, the flags and the selection by id (else its position),
pauses in the action list and runs at once on return; a failed one keeps the
rows and shows the problem.

The panel captures `ctrl+h` and `ctrl+o` in `plugin.toml`, and they never reach
the query input, in any kind. The wide panel also captures `ctrl+t`. If you rebind noctalia's Cancel to one of them,
the host wins and the panel loses that key. A flag chord wins over a Validate
rebound to it.

### Sources are commands

Query bodies run on the window manager's thread, so a source that runs programs
or reads many files is a command (a script), never a `defquery`; keep
`defquery` for cheap, pure work such as a fixed list of actions. The opener
reads what it needs on the WM thread (the project root, the scope) and writes it
into the argvs, so a flag toggle or a refresh reruns the same argv and the root
cannot change while the panel is open. The scripts are yours: they live in your
config, not in orrery (decision DEC-439). There is one exception, authorised by
DEC-468: orrery ships `orrery-project-files`, the source of its
[file picker](../../docs/projects.md#finding-a-file).

### Paged sources

Set `"paged": true` for a source whose rows may exceed the output cap. The
picker appends the path of a private temporary directory to `source` after
the enabled flags. Write ordinary JSON row arrays to `1.json`, `2.json`, and
so on in that directory, then print the number of pages as a decimal integer
on stdout and exit successfully. Each page may contain up to 512 rows and
256 KiB of JSON. Print `0` for an empty list. The picker reads pages in order,
checks ids across the entire list and cleans up the directory once the source
and any pending reads have returned. A page error or failed producer makes
the whole fetch fail. `actions` still prints its usual JSON array.

Paged sources use the same fuzzy score, stable top 80 and total match count.
The picker ranks a nonempty query in batches, shows "Searching…" while
waiting and enables picking once the result is complete. A newer query or
source supersedes earlier work.

### Limits

- noctalia's `runAsync` times a command out after 5 s, and the picker passes no
  timeout, so every command it runs is held to that: a source, `actions`,
  `action` or `delete` that takes longer is killed and shows as a failure (a
  fake Delete of 6 s did).
- Output over 1 MiB is cut. The reply is then a problem and shows no rows, even
  if the part kept would decode. A paged source avoids this cap on row data,
  since stdout carries only the page count.
- Every kind draws the top 80 matches; the status line counts all of them.
- A reply that was queued before Escape can still run its action. Rarer: if
  the panel is reopened before the script handles the close, that action's close
  also closes the new panel. Slow `actions` lookups make it likelier.

### Example

orrery's own `find-project-file` is a rows request with pages, a flag and actions: see
[finding a file](../../docs/projects.md#finding-a-file) to use it or add to its actions.
Here is a smaller one to write yourself, for your init file. It lists the commits of the
current [project](../../docs/projects.md), Ctrl+H adds those of all branches, and Enter
shows one in a terminal.

```lisp
(defun json-object (&rest fields)
  (let ((object (make-hash-table :test #'equal)))
    (loop for (key value) on fields by #'cddr do (setf (gethash key object) value))
    object))

(orrery:defcommand find-commit ()
  "Pick a commit of the current project, and show it in a terminal."
  (let ((root (orrery:current-working-directory))) ; read before the panel opens
    (if (null root)
        (orrery:refuse "this context has no project directory")
        (progn
          (orrery:leave-keymap)
          (orrery:spawn
           (list "noctalia" "msg" "panel-open" "orrery/picker:pick"
                 (com.inuoe.jzon:stringify
                  (json-object
                   "kind" "rows" "prompt" "Find commit"
                   "source" (vector "/home/me/.config/orrery/bin/commits" root)
                   "flags" (vector (json-object "key" "ctrl+h" "arg" "all" "label" "all"))
                   "action" (vector "orrery" "show-commit" root)))))))))

(orrery:defcommand show-commit ((root string) (hash string))
  "Show the commit HASH of the checkout at ROOT."
  (orrery:open-terminal
   :directory root
   :command (list "git" "-c" "core.pager=less -R" "show" hash)))

(orrery:bind '("h" "Super+h") 'find-commit :keymap 'orrery:project-mode)
```

Argvs are vectors, so jzon writes them as arrays. `spawn` gets a list, so no shell reads
the request. The source is a script, `commits ROOT [all]`, which needs git and jq on
noctalia's PATH:

```sh
#!/bin/sh
git -C "$1" log -n 200 --format='%H%x09%s' ${2:+--all} |
  jq -Rnc '[inputs | split("\t") | {id: .[0], title: .[1:] | join("\t")}]'
```

The same request from a shell:

```sh
noctalia msg panel-open orrery/picker:pick '{"kind":"rows","prompt":"Find commit","source":["/home/me/.config/orrery/bin/commits","/src/proj"],"flags":[{"key":"ctrl+h","arg":"all","label":"all"}],"action":["orrery","show-commit","/src/proj"]}'
```

## Key help

While a mode is up, a panel at the bottom of the screen lists its keys, what each
runs and a summary. It closes when the mode ends.

`Super+Shift+slash` shows every key bound at root instead, in columns under their
headings. The next key closes it and does nothing else. Keys that differ only in a
side or a number share a row, such as `Super+1–9`. A key with no heading is under
"Other": `bind` takes a [`:heading`](../../docs/keys.md#binding-keys).

Both panels read the live keymaps, so they show your own binds. They need no
binding and take no keyboard focus.

Passthrough opens no panel. orrery itself says that it's on and which key leaves it:
see [modes](../../docs/keys.md#modes). The badge below stays up while it's on.

One setting, `quiet_modes`, lists the modes that show no panel, by name. By
default those are the switcher, reach and passthrough. Setting it replaces the list:

```toml
[plugin_settings."orrery/keys"]
quiet_modes = ["*switcher-keymap*", "*reach-keymap*", "*passthrough-keymap*", "split-mode"]
```

The `follow` script listens to orrery's
[`keymap` and `focused_container` events](../../docs/control-socket.md#the-events), and
connects again when orrery restarts. It finds the socket as the CLI does, from `ORRERY_SOCKET` or
`WAYLAND_DISPLAY`.

### The bar widget

The bar widget `orrery/keys:passthrough` shows the layout of the container that holds the
focused window, as the icon orrery can draw in
[its own bars](../../docs/configuration.md) (`orrery:*layout-icons*`), in the bar's text
colour. Its tooltip names the layout. Add the widget, "orrery keys and layout", to a
section of the bar in noctalia's settings.

- In a context [embedded](../../docs/contexts.md) in another, it is the layout of the
  embedded one.
- It is hidden when no window has the focus, for a floating window in no container, and for
  a layout rule of your own, which has no icon.
- The icons are orrery's built-in ones, whatever your style's `:layout-icons` says.

<a id="the-passthrough-badge"></a>In passthrough every key goes to the window, so orrery
looks dead to anyone who turned it on by accident. While it's on, a badge in the theme's
error colour takes the icon's place. It shows for any passthrough keymap, one of your own
included: a sticky one with `:cancel nil` and `:eat nil`, and without `:through t`.

After an upgrade that changes the plugin, run `noctalia msg config-reload` and restart
orrery. Until orrery restarts, an older one may not know the events the new plugin asks
for. Then there is no key help, icon or badge.

## Dependencies

- **noctalia**: v5.7.0 or later (plugin API 57) for the picker, and v5.8.0 or later (plugin
  API 62) for `keys`.
- **grim, ImageMagick (`magick`), jq**: the preview only. The Nix packages carry them.
  Without them the
  preview pane shows no image and the picker still works.
- **socat**: `keys` only. The packages bring it. Without it no panel opens, and the bar
  widget stays hidden.
- **fd (or fdfind), jq, mktemp**: `orrery-project-files`, which lists a project's files,
  unless it comes from a Nix package, which carries its own. See
  [what each part needs](../../docs/projects.md#what-each-part-needs).
- **`orrery` on noctalia's PATH**: without it the picker lists nothing, and no key
  help opens. It needs
  jq and socat on that PATH too, unless it comes from a Nix package.

## What they read

The picker reads orrery's `windows`, `contexts`, `pads`, `tree` and `plan` queries, and the
`keys` its `keymap` query and its `keymap` and `focused_container` events (see
[docs/control-socket.md](../../docs/control-socket.md)). Their fields are
provisional (REQ-046) and may change with orrery, so update the plugins
with orrery.

The picker's `preview` takes `preview window IDENTIFIER WIDTH HEIGHT OUT` and
`preview box CONTEXT [CONTAINER] OUT`. `PREVIEW_PLAN` and `PREVIEW_WINDOWS`
stand in for the replies when trying it.

## Tests

The pure modules under each plugin's `lib` are tested with the `luau` CLI by the
`luau-test` recipe in `justfile`, which `just gate` includes.
