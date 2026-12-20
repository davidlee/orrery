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
| noctalia picker plugin: window, context and tree kinds, previews; `panel-picker` | `noctalia/picker/`, `init.lisp` | — (shell side) | SL-042 (IMP-139, IMP-147) | in design |
| `windows-with-identifier` query | `init.lisp` | `window-item` | SL-042 (IMP-148) | in design |
| `preview-boxes` query | `init.lisp` | `laid-out-output`, `output-rect` | SL-042 (IMP-148) | in design |
| `contexts-with-recency` query | `init.lisp` | `context-item`, `wm-contexts` | SL-042 (IMP-148) | in design |
| tree marks parsed from line text in the picker | `pick.luau` | — | SL-042 (IMP-146) | in design |
| `*attach-and-focus*`: attach, then focus a held window | `init.lisp` | — | SL-042 (IMP-139) | in design |
| key help panel: `keys.luau`, mode wrappers | `init.lisp`, `noctalia/picker/` | `json-object`; wraps `enter-mode`/`leave-mode` | IDE-029 | started |
| window clipboard: `copy-windows`, `paste-windows` | `init.lisp` | `selected-run-windows`, `focused-window` | IDE-036 | open |
| move tail: `*move-tail*`, `move-then-tail`, `wrap-root-anyway` | `extend.lisp` | `tree-child`, `normalise`, `container`, `side-rule`, `side-ordered`, `fresh-child`, `child`, `tree-remove-windows`, `edit-focused-window` | IMP-120 (RFC-004 T9) | triaged |
| master-stack entry from above or below makes the master | `extend.lisp` | `master-stack-entry` | IMP-120 | triaged |
| `show-tree` at the REPL | `extend.lisp` | `orrery.commands::tree` | IDE-009 | open |
| `float-shadow` | `commands.lisp` | `*shadow-offset*` | IMP-119 | started |
| per-context title bars: `plan-inputs` wrapper, toggles | `commands.lisp` | none (missing extension point) | IMP-116 (SL-026 abandoned) | started |
| `strip-width-cycle` | `commands.lisp` | — | IMP-018 | removed from config 2026-12-20; `cycle-column-width` (SL-034) replaces it |
| keys bound to lambdas (raise-or-run, move tail, pads, contexts by number) | `bindings.lisp` | — | IMP-019 | open |
| `fold`, `fold-root` | `commands.lisp` | — | IDE-021 (promoted by SL-024) | leftover copy removed 2026-12-20 |
| style, shell commands, `define-app-pad`, `toggle-gaps`, `toggle-share`, `strip`, services | all | — | stays | — |

The SL-042 rows go first: they hold most of the reaches. Once they are
promoted, moving the config off `in-package orrery` leaves the extension rows
(`extend.lisp`, title bars, shadow) as this chore's gaps.
