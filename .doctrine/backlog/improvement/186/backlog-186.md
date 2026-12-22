# IMP-186: Show the seat's active keymap in the bar, so passthrough is never silent

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Landed:** IMP-194 done: `keymap` event and snapshot `keymap` fact (name/exit/cancel/doc), `keymap-events` (src/model/events.lisp:349), `state-keymap` (src/wm/restore.lisp:409) [read]; key-help panel shipped (contrib/noctalia/keys; IDE-029 promoted) [read]. No bar widget/badge: IDE-026 open; no active-keymap query, only static binds query (src/commands/queries.lisp:100) [read].
- **Left:** Build the noctalia bar widget/badge showing non-root keymaps, passthrough unmistakable.
- **Out of date in the text below:** "no query" still true, but the push now exists (IMP-194); IDE-029's enter/leave hook is that event.


## Problem

Super+Escape toggles `*passthrough-keymap*` (DEC-057): a sticky keymap that
neither eats keys nor has cancel keys, so every key goes to the focused window.
Nothing shows that it is on. Entered by accident, it looks like orrery has
died: no binding fires, nothing is logged, and the WM thread is healthy.

Observed 2026-12-19: the session "stopped working" an hour after a restart. The
control socket answered and the log was clean; a read over the REPL showed the
only seat in `*PASSTHROUGH-KEYMAP*`. Super+Escape recovered it.

## Want

The bar shows the seat's active keymap whenever it is not `*root-keymap*`, with
passthrough made unmistakable (e.g. a coloured "PASSTHROUGH" badge). Other modes
(resize, split, selection, switcher) can show their name more quietly.

## Mechanism (to settle)

- orrery side: expose the seat's keymap. There is no control-socket query for
  it today (`orrery commands` lists none); a `mode`/`keymap` query, or a field
  on an existing one, is the least. A push on entering and leaving a keymap is
  better, and is IMP-008's state-change feed.
- noctalia side: a bar widget in the plugin IDE-026 proposes. IDE-029's
  enter/leave hook for modal key help is the same hook; build it once.

## Related

- RSK-005: a seat stuck in a key-eating mode. Passthrough is not key-eating,
  but the failure looks the same to the user.
- IDE-029: key help panel for a modal keymap (same enter/leave hook).
- IDE-026: noctalia plugin for orrery state (where the widget lives).
- IMP-008: state-change feed (push instead of polling).
