# IMP-208: Send picker: move the selection to a context chosen in the picker, and rename a context from the list

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Asked 2026-12-21: a picker for "send (selection | focus) to context", and,
for bonus points, (re)name a context from the list.

## What exists

- `move-to-context DESIGNATOR` already moves "the selection": the run, else
  the outlined container, else the focused window. No WM-side change needed.
- The noctalia picker plugin (`contrib/noctalia/picker`, IMP-139) has a
  `context` kind (switch) and an `embed` kind cloned from it. A request may
  override `prompt` and `action`, so a send picker is
  `{"kind":"context","action":["orrery","move-to-context"]}`.
- `rename-context NAME [CONTEXT]` takes a context designator, so the picker can
  rename the selected row with `orrery rename-context NAME @id`.

## Sketch (rev 2, 2026-12-21: create, carry and pads in scope)

### WM side (`src/commands`)

1. `carry-to-context DESIGNATOR`: missing today (only previous/next exist);
   `carry-items` already does the work.
2. A new name creates a context. `switch-context` already names the trailing
   context when given an unknown string; extract that into one helper
   (`context-named-or-new`) and use it in `switch-context`, `move-to-context`
   and `carry-to-context`. No parallel copies.
3. A `pads` query: each pad that is defined (`*pads*`) or exists (a context
   outside the sequence): name, id (null until made), defined, shown, window
   ids. Nothing lists pads today.

### Picker (`contrib/noctalia/picker`)

4. Kind `send`: the contexts in sequence, then the pads (pad glyph). The current
   context is inactive. Keys:
   - Enter: send. A context runs `move-to-context`; a pad runs `send-to-pad
     NAME`, which takes the focused window only and floats it.
   - Shift+Enter: carry. A context runs `carry-to-context`; a pad runs
     `send-to-pad` then `show-pad`.
5. Create: when the query is non-empty and matches no name exactly, a final row
   "New context ‘q’" (and "New pad ‘q’" in `send`). Its designator is the
   name. The `context` (switch) kind gets the row too: `switch-context`
   already creates.
6. Rows carry their own designator (`@id`, or a name for a row with no id),
   so the action/delete plumbing appends that rather than `"@" .. item.id`.
7. Rename on the context kinds: `ctrl+r` turns the panel into a rename prompt
   for the selected context; Enter runs `orrery rename-context TEXT @id`,
   refetches, returns to the row. Pads are not renamed.
8. A key-hint line in the panel, per kind (e.g. "Enter send · Shift+Enter
   carry · Ctrl+R rename · Tab view"); the plugin header comment and
   `contrib/noctalia/README.md` say the same.
9. `pick-send-panel` command, default `Super+Shift+j`.

### Tests

- Lisp: carry-to-context; move/carry/switch with a new name; the pads query.
- Luau: send rows (order, inactive current, create row rules, designators);
  request merge for `send`.
- Key flow in the panel: by hand.

## Decided (2026-12-21, user)

- Send to a new context by name: in scope (sketch item 5).
- Carry: in scope, as Shift+Enter, documented in the picker (items 4, 8).
- Pads as destinations: in scope (items 3, 4).
- A run or container sent to a pad: split off to IMP-209 (move a floating
  container between contexts). Until then a pad row sends the focused window,
  and the hint says so; IMP-209 switches it to the selection.

## Progress (2026-12-21)

Implemented in one commit ("IMP-208: send picker …"). Gate green (unit, Luau,
lint 0 warnings); integration suite and perturbation run not run (no slice).

- WM: `carry-to-context`; `context-named-or-new` shared by `switch-context`,
  `move-to-context`, `carry-to-context` (`run-to-context` holds the move/carry
  shape); `pads` query in `src/commands/pads.lisp`.
- Picker: `lib/destinations.luau` (pure: designators, send choices, pad items,
  create rows, commands, rename command) with tests; `Rows.padRow`,
  `createRow`, `destinationRow` (and `choiceRow`, shared with `embedRow`).
  `pick.luau`: `send` kind, `more`/`create` in `visibleItems`, `runAll` for
  command sequences, rename mode, hint line, `refetch`. `plugin.toml` captures
  `shift+enter` and `ctrl+r`.
- `pick-send-panel` on `Super+Shift+j`. Docs: contrib README, docs/contexts,
  docs/keys, docs/control-socket.

Not verified: the panel's key flow in a running noctalia (send, carry, a new
row, a pad row, Ctrl+R rename and return to the row). Glyph names `note` and
`plus` assumed present in noctalia's icon set.

Deviation from sketch: the `send` kind ignores the request's `action` (it
runs its own commands); documented in the plugin header and README.
