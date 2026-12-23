# IMP-225: Project file finder in the picker: a files kind with a key to show hidden files, and an action menu on the chosen file

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

The config prototype (`~/.config/orrery/projects.lisp`, 2026-12-23) finds a
file of the current context's project, then offers a menu of things to do with
it. `Super+a f` runs it; Strata moved to `Super+a Shift+f`. Both steps are
`noctalia dmenu` pickers that hand their line back to an orrery command:

```
find-project-file ─▶ cd ROOT && fd … | noctalia dmenu | orrery act-on-file -
act-on-file FILE  ─▶ labels | noctalia dmenu | orrery act-on-file FILE -
act-on-file FILE LABEL ─▶ spawn the action's shell command
```

- `*file-actions*`: (LABEL FUNCTION) rows, FUNCTION making the shell command
  from the absolute path: open in Emacs (raise-or-run), new Emacs frame,
  xdg-open, copy absolute or relative path, terminal in its directory, Strata.
- `*project-hidden-directories*` (`.doctrine`): hidden directories listed
  besides fd's non-hidden files.

## Gaps the prototype marks

- **No keys in the picker.** `noctalia dmenu` takes lines and prints one; it
  cannot bind a key or reload its list. Wanted: a key (Ctrl+H) that toggles
  hidden files. The allowlist stands in for it.
- **Drowned list.** In this repo `.doctrine` lists 3426 files beside 280
  others; dmenu's ranking over a long path list is untested.
- **Stale root.** The first step hands back a path relative to the root; it is
  resolved against the project current when the second step runs, so a context
  change in between resolves it against another project.
- **Two launcher trips** for one act, and no preview of the file.

## Behaviour wanted

A files kind in orrery's picker (`contrib/noctalia/picker`), which already
captures keys (Ctrl+R, Tab, Delete):

- Rows: the project's files, relative to its root, ignore files honoured.
- A key toggles hidden files (minus `.git`).
- Enter runs the default action; a key, or Tab, opens the action list on the
  selected file in the same panel.
- Possibly a preview pane, as windows have (IMP-147).

## Open questions

- Where file listing lives: an orrery query (`project-files`) needs orrery to
  know a project's root. SL-048 made context attributes orrery's, so the
  `project` attribute is stored there, but the registry that maps it to a root
  is still config (`project-registry.lisp`). Or a kind fed by any command's
  rows, the same question IMP-211 asks.
- Where the actions live: config, as `*file-actions*` does, with the picker
  only presenting them.
