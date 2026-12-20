# IMP-194: A keymap event on the event stream: the seat's active keymap

Part 2 of promoting IDE-038 (root key help). Sketch agreed by the user, 2026-12-20.

## What

An event on the event stream (`subscribe`) when the primary seat's active keymap
changes: its name, and the mode's exit rule, cancel keys and documentation, which
the key help panel shows in its header. The `snapshot` event carries the same, so a
client that has just connected knows the mode.

It replaces the config's wraps of `enter-mode` and `leave-mode`
(`sb-int:encapsulate`). DEC-223 rules out hook machinery, and the event stream
(IMP-008) is already there. IMP-186 (the active keymap in the bar) reads it too.

## To settle in the work

- `publish-state` sends only when the snapshot differs, so the snapshot
  (`src/model/restart-state.lisp`) needs the keymap, as it has the keyboard fact. It
  must not reach the saved file: a restart returns to root.
- The memory `windows-field-reaches-events` lists the places a new fact touches.

## Done (2026-12-20)

- The `keymap` event, and a `keymap` object in `snapshot`: `name`, `exit`, `cancel`,
  `doc`. It comes before `focus` in the order of one change. `exit` is null and
  `cancel` empty at root, where a keymap's mode options mean nothing. `cancel` lists
  the keys orrery adds, with a release mode's held modifiers, and leaves out one
  the mode binds itself (`injected-cancel-keys`).
- The snapshot's fact is `keymap-fact` (`src/model/keymap.lisp`). Tests check that it
  counts as a change and that the saved file's text does not change with it.
- An event says that the keymap in effect changed, not that its binds did. A key
  bound while a panel is up is not told.
- Unit, Luau, lint, integration and the default-perturbation run are green. The
  event has not been seen on a live session's socket.
