# CHR-030: Config in its own package: move init.lisp off in-package orrery; file each :: reach as a gap

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

PRD-003 OQ-3: config lives in its own package and uses exported names; `::`
stays as the escape hatch. Move `~/.config/orrery/init.lisp` to its own
package (e.g. `orrery-user`, using `orrery`), and file a backlog item for
each `orrery::` reach it still needs: each is a missing extension point or a
promotion candidate. Can run before the tech spec; its gaps feed it.

## Inventory: what the config holds to move (2026-12-18)

Surveyed from `~/.config/orrery` (`init.lisp`, `commands.lisp`,
`extend.lisp`, `noctalia/picker/`). Each row is a prototype or reach. The
owner is the item or slice that moves it into orrery. "Stays" means personal
config built on exported names: nothing to promote.

| config form | file | reaches (`::`) | owner | state |
|---|---|---|---|---|
| noctalia picker plugin: window, context and tree kinds, previews; `panel-picker` | `noctalia/picker/`, `init.lisp` | — (shell side) | SL-042 (IMP-139, IMP-147) | done 2026-12-19 |
| `windows-with-identifier` query | `init.lisp` | `window-item` | SL-042 (IMP-148) | done 2026-12-19 |
| `preview-boxes` query | `init.lisp` | `laid-out-output`, `output-rect` | SL-042 (IMP-148) | done 2026-12-19 |
| `contexts-with-recency` query | `init.lisp` | `context-item`, `wm-contexts` | SL-042 (IMP-148) | done 2026-12-19 |
| tree marks parsed from line text in the picker | `pick.luau` | — | SL-042 (IMP-146) | done 2026-12-19 |
| `*attach-and-focus*`: attach, then focus a held window | `init.lisp` | — | SL-042 (IMP-139) | done 2026-12-19 |
| key help panel: `keys.luau`, mode wrappers | `init.lisp`, `noctalia/picker/` | `json-object`; wraps `enter-mode`/`leave-mode` | IDE-029 | done: the item is resolved, and the config holds no copy (2026-12-21) |
| window clipboard: `copy-windows`, `paste-windows` | `init.lisp` | `selected-run-windows`, `focused-window` | IDE-036 | retired 2026-12-20, with `pick-window-panel`; orrery's own replace them |
| move tail: `*move-tail*`, `move-then-tail`, `wrap-root-anyway` | `extend.lisp` | `tree-child`, `normalise`, `container`, `side-rule`, `side-ordered`, `fresh-child`, `child`, `tree-remove-windows`, `edit-focused-window` | IMP-120 (RFC-004 T9) | retired 2026-12-20; plain `move` and orrery's own entry replace it |
| master-stack entry from above or below makes the master | `extend.lisp` | `master-stack-entry` | IMP-120 | retired 2026-12-20; plain `move` and orrery's own entry replace it |
| `show-tree` at the REPL | `extend.lisp` | `orrery.commands::tree` | IDE-009 | open |
| `float-shadow` | `commands.lisp` | `orrery.model::*shadow-offset*` | IMP-119 | started |
| per-context title bars: `plan-inputs` wrapper, toggles | `commands.lisp` | none (missing extension point) | IMP-116 (SL-026 abandoned) | done: the item is resolved, and the config holds no copy (2026-12-21) |
| `strip-width-cycle` | `commands.lisp` | — | IMP-018 | removed from config 2026-12-20; `cycle-column-width` (SL-034) replaces it |
| keys bound to lambdas (raise-or-run, move tail, pads, contexts by number) | `bindings.lisp` | — | IMP-019 | done 2026-12-20: rows |
| `move-focused-window` (contexts by number) | `commands.lisp` | `focused-window` | IMP-074 | retired 2026-12-20; `move-to-context` replaces it |
| `minimise-tier` | `commands.lisp` | `focused-window`, `focused-cell`, `find-by-wire-name` | IMP-199 | retired 2026-12-20; orrery's own replaces it |
| `apply-rule`, `layout-rule-mode` | `commands.lisp`, `bindings.lisp` | `selected-run` | IMP-198 | retired 2026-12-20 |
| `drag-to-other-layer` | `init.lisp` | — | IMP-188 | retired 2026-12-20; Shift held during a drag replaces it |
| `fold`, `fold-root` | `commands.lisp` | — | IDE-021 (promoted by SL-024) | leftover copy removed 2026-12-20 |
| `toggle-share`, `strip` | `commands.lisp` | — | IMP-201 | retired 2026-12-20; orrery's own replace them |
| `pick-context-panel`, `pick-tree-panel`, `toggle-launcher`, `open-session-panel` | `init.lisp`, `bindings.lisp` | — | IMP-203 | retired 2026-12-20; orrery's own replace them |
| `define-app-pad`: several app ids, case ignored | `init.lisp` | `orrery.wm:window-app-id` | IMP-206 | retired 2026-12-21; `define-pad` takes a list and ignores case |
| `include-keymap`, `bind-arrows` (unused) | `extend.lisp` | `orrery.model:keymap-keys`, `orrery.model:keymap-lookup` | IMP-044 | started |
| style, shell commands, services | all | — | stays | — |

The SL-042 rows are promoted. Of the reaches left (2026-12-20), `extend.lisp` has
one, `orrery.commands::tree` for `show-tree`. The
other files no longer reach into `orrery.commands`.

## Sketch (agreed 2026-12-21)

`init.lisp` defines `orrery-user`, using `cl` and `orrery`, and all four files are in it.
A name `orrery` does not export is written with its package where it is used.

## Outcome (2026-12-21)

Built as sketched. The move exposed three reaches that being in `orrery` had hidden:
`window-app-id`, `keymap-keys` and `keymap-lookup`, which the layer packages export and
the facade does not. With `*shadow-offset*` and `tree`, five remain, each owned in the
table above.

The old and new config, loaded without a compositor, give the same 184 bindings, style
and rules, with no warnings, on this revision and on the `stable` worktree. The
live session has not been restarted on it yet.

The first load needs a restart, not a reload: in an image that loaded the old config,
`start-ghostty` is refused, since `orrery::start-ghostty` holds the wire name.
