# IMP-249: Picker preview: a key toggles a row's screenshot and its text

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

The zmx picker's preview command returns a window capture and the terminal's
recent text together, and the picker shows the text only when the capture
fails. A wide terminal scaled into the pane is hard to read (QUE-017).

## Sketch (agreed with the user, 2026-12-26)

- Ctrl+T in the wide panel prefers a command preview's text to its capture or
  image, for every row that has text; again to stop.
- The choice is the picker's own state: kept across rows, refreshes and opens,
  until the plugin reloads. The capture stays the initial default.
- The hint line shows the key, with a tick when on.
- Not one of the request's `flags`: those add an argument to the source, so
  one would list the rows again and leave the preview as it was.
- No change to the request, the reply or the config.

QUE-017 is settled by the user's trial of it.

## Built (2026-12-26)

`Rows.previewForm` chooses the form; `pick.luau` holds the choice and the key.

Tried in a private headless river with noctalia, the default config and a
synthetic source whose rows had both forms, a capture only and text only.
Ctrl+T swapped capture and text in the list and in the action list; the text
held through a refresh and a reopen; a row with only a capture kept it; typing
still reached the query. At most one capture file was kept, and none after
closing. Not tried: a real zmx session, or a full-screen program's text.

Promoted at 4d20e2e7. The user tried it live on 2026-12-26: it works, and the
screenshot stays the default (QUE-017).
