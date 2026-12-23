# ISS-073: Tree picker shows an embed as a window titled with its context id

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Reported by the user, 2026-12-23: on `Super+Shift+t` (`pick-tree-panel`), a
context made of embeds shows rows like `[window glyph] z74bfj6  ×1.24`, which
tell the reader nothing.

## Cause [read]

- The `tree` query (`src/commands/queries.lisp`, `tree-items`) gives an embed
  `:kind "embed"`, `:id` the home context's id, and the home's name only
  inside the formatted `:text`. The structured fields `title` and `app-id`
  are nil.
- The picker's `treeRow` (`contrib/noctalia/picker/lib/rows.luau`) has a
  branch for `container` only; anything else goes to `windowFields`, whose
  title falls back to `str(w.id)` and glyph is `app-window`.
- The query lists an embed's windows under its home, not here, so the picker
  shows nothing inside the embed.

## Evidence [read, live session 2026-12-23]

`orrery --json tree` on the host `@xz6zfbs` serves the two rows seen:

```
{"kind":"embed","id":"z74bfj6","text":"  embed \"flakes\"  @z74bfj6  ×1.24","title":null,"app_id":null,...}
{"kind":"embed","id":"v3hw4h8","text":"  embed \"orrery\"  @v3hw4h8  ×1.2","title":null,"app_id":null,...}
```

The user's comparison, `orrery tree` on `@v3hw4h8` (the "orrery" embed's
home), lists a `run-h` root with seven windows, one in an accordion. That is
what the picker row for the embed should open onto.

## Fix, proposed

1. The query serves the embed's home name as a structured field (e.g.
   `name`), so the client does not parse `:text` (DEC-119 keeps formatting in
   the query; the fields are for clients).
2. `treeRow` gets an `embed` branch: its own glyph, title the home's name
   (or "no context"), subtitle "embed".
3. To settle: whether the picker expands an embed's tree inline (its windows,
   indented under it), so choosing one focuses it. The user's comparison
   points to yes: the picker is for reaching windows. The query (`tree` on
   the host) or the client (one `tree` request per embed) could do it; the
   query is simpler for every client. Nested embeds need the cycle guard IDE-024 already
   requires.

## Relations

`IDE-024`, `SL-043` (embeds prototype), `IMP-222` (descend into an embed:
choosing the embed row could descend).
