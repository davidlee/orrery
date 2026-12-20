# IMP-195: Key help as a core plugin, orrery/keys, and Super+Shift+slash at root

Part 3 of promoting IDE-038 (root key help) and IDE-029 (key help for a mode).
Sketch agreed by the user, 2026-12-20.

## What

- `contrib/noctalia/keys`, id `orrery/keys` (DEC-386): the mode panel and the root
  panel, from the config's `noctalia/keys`, and a service that follows the keymap
  event (IMP-194) and opens and closes them. It reads the binds with
  `orrery --json keymap NAME` (IMP-193).
- Families are folded in the plugin: binds that differ only in a side or a number
  share a row. So is the key labelling (`←`, `PgUp`). Both are pure Luau, tested
  by `just luau-test`.
- `root-keys-mode`, one-shot and empty, on `Super+Shift+slash` at root.

Afterwards, with the user and once promoted: retire `root-keys.lisp`, the key help
section of `init.lisp` and `noctalia/keys` from the config.

## To settle in the work

- Which modes show a panel: the config lists them (`*key-help-modes*`), leaving out
  the switcher and passthrough. A plugin setting would do.
- `noctalia.runStream` follows the event stream; `panel-open` takes a context but
  `togglePanel` does not.
- `doc` in the keymap event is null for every shipped mode: `defkeymap` takes no
  docstring. The config sets its modes' docs with `(setf documentation)`.

## Progress (2026-12-20)

The plugin is built in `contrib/noctalia/keys`, with `root-keys-mode`, its key, the
flake's wrapper and the docs. Promoted by the user
on 2026-12-20, and the config's copy retired the same day (below).

| file | what |
|---|---|
| `follow` | shell: subscribes to `keymap` with socat, prints each line, reconnects |
| `follow.luau` | the service: queries the binds, opens and closes the panels |
| `lib/help.luau` | which help an event calls for; `latest`, one panel message at a time |
| `lib/binds.luau` | the query's items as rows: key labels, families, summaries |
| `lib/columns.luau` | the root panel's columns, wide sections below the last two |
| `mode.luau`, `root.luau` | the panels, which only draw |

Choices made:

- The setting `quiet_modes` lists the modes with no panel: passthrough, reach and
  the switcher by default. The config lists the modes that have one instead, so
  split-mode and group-mode newly show help. The user agreed.
- Only the root panel folds families. The mode panel keeps a row per command, each
  with its summary.
- `follow` is a script of the plugin's, as `bin/orrery` stays generic (DEC-119).
- The picker's test helper moved to `contrib/noctalia/check.luau`, for both plugins.

Checked:

- Unit, Luau, lint, integration and the default-perturbation run are green. The
  Luau tests came after the code, so each module was mutated: all 37 mutants fail.
- Seen in a private headless river at 3840x2160, with its own noctalia 5.8.0, this
  orrery and the shipped keymap: real keys open and close both panels, passthrough
  opens none, and a panel closes when orrery stops and opens again after a restart.
  Not seen in the user's session, nor with the user's config.
- The user's config loads with the same keymaps as before.
- That run found `follow` living on after noctalia when no orrery was up. It now
  writes a blank line on each pass, and ends when that fails. With orrery up, it
  ends at the next keymap event.

Read in noctalia's source: `noctalia.json.decode` gives nil for null, and a
`string_list` setting reaches a script as an array, its default included.

Open:

- The mode panel's header has no description for a shipped mode, as `defkeymap`
  takes no docstring: IMP-196.

## The config's copy retired (2026-12-20)

- Gone from `~/.config/orrery`: `root-keys.lisp`, `noctalia/keys` and the key help
  code in `init.lisp`. `bindings.lisp` uses `defkeymap` for the root keymap, with
  its headings. The modes' descriptions stay in `init.lisp`: the mode panel shows
  them. The config loads with the same keymaps, and every root key has a heading.
- In noctalia, `orrery-config/keys` and its source are removed and `orrery/keys` is
  enabled. Its service is connected to the live orrery.
- orrery restarted at 17:21: the live keymap has its headings, and the service
  connected again by itself. The user confirmed the panels, and that split-mode and
  group-mode show one.
