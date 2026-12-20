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
