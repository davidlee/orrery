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

The user's comparison, `orrery tree` on the same host, prints
`embed "flakes"  @z74bfj6  ×1.24` and `embed "orrery"  @v3hw4h8  ×1.2`: the
CLI line names the home; the picker row does not.

## Fix, proposed

1. The query serves the embed's home name as a structured field (e.g.
   `name`), so the client does not parse `:text` (DEC-119 keeps formatting in
   the query; the fields are for clients).
2. `treeRow` gets an `embed` branch: its own glyph, title the home's name
   (or "no context"), subtitle "embed".
3. To settle: whether the picker expands an embed's tree inline (its windows,
   indented under it), so choosing one focuses it. Probably yes: the picker
   is for reaching windows. The query (`tree` on
   the host) or the client (one `tree` request per embed) could do it; the
   query is simpler for every client. Nested embeds need the cycle guard IDE-024 already
   requires.

## Relations

`IDE-024`, `SL-043` (embeds prototype), `IMP-222` (descend into an embed:
choosing the embed row could descend).

## Sketch (2026-12-30)

The user settled the open question the same day: the picker lists an embed's windows under
it, and the `tree` query supplies them.

```
orrery tree                                   picker
context @xz6zfbs  camera 0  floats 0
share-h                                       ▾ share-h
   foot  "~"  @a                                  ~            foot
  embed "flakes"  @z74bfj6  ×1.24               ▾ flakes       embed     ×1.24
     emacs  "init.lisp"  @x                         init.lisp  emacs
    share-v                                       ▾ share-v
```

**Query** (`src/commands/queries.lisp`, `src/model/tree.lisp`)

- After an embed's item come the items the host shows through it, one level deeper. The
  embed's own item stands for its home's root container, so that root gets no row.
- What is listed is what `shown-tree` shows. A window the host also holds is listed once, as
  the host's own; one that two embeds hold is listed under the first; an embed inside an
  embed is not shown, so no cycle can arise. `shown-tree` builds a list of each embed and its
  tree on the way: that step becomes a function, which the query calls too. No second walk.
- An embed that shows nothing keeps its row.
- A new field, `name`: the context's name, on `context` and `embed` items; null on the rest.
- `minimised` stays the item's own state, as stored at home.

**Picker** (`contrib/noctalia/picker`)

- `treeRow` gets an `embed` branch: its own glyph, the name as title ("no context" when the
  home is gone, the id when it has no name), "embed" as subtitle.
- An embed folds, opens and takes Tab, left and right as a container does; one predicate,
  "can hold rows", replaces the `kind == "container"` tests that mean that. A query matches
  its name.
- Its preview is its home's box, as a context row's is.

**What the commands do** (unchanged)

- Enter on a window in an embed focuses it here, without leaving the host.
- Delete on one detaches it from the embed's home, where it is stored (`detach-window`).
- Delete on the embed's own row does nothing.

**Contract change:** the `tree` query's documentation now says an embed's windows are "listed
there and not here". `docs/control-socket.md` and the noctalia README change with it. In this
repository and the user's config, only the picker and the config's `show-tree` read the query,
and `show-tree` only prints it.

**Tests:** the query's items and lines for a host with an embed: nesting, a window held twice,
two embeds, an empty one, one whose home is gone. In the picker's: the row, the fold and the
name match.

## Done (2026-12-30, 6f39d3d5a)

Built as sketched, with one difference: `name` is null both for a home without a name and for
one that is gone, so the picker titles either row with the id. An embed whose home is gone is
removed from its host anyway (`drop-homeless-embeds`).

The gate and the integration suite pass. The picker's rows, folding and matching are tested as
pure Luau; the panel itself (`pick.luau`: glyph, keys, preview) has not been seen live yet.

For `IMP-222` (descend into an embed): Enter on an embed's row folds it, as on a container's.

**Live check passed** (user, 2026-12-30): the picker looks right in the live session.
