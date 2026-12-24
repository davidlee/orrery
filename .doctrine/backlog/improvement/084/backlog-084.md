# IMP-084: Windows carry extension attributes: external tools set key/value tags, the socket sets them and queries list them

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

The user wants an integration affordance: launch a window, mark it, and later
find it in a query or act on it from a window rule. The recurring shape from
other window managers is that the launcher and the widgets have no channel
into the WM beyond a CLI, so the WM has to hold a small free-form record the
outside world can write.

This is RFC-001's named gap, under § Gaps: "windows carry no properties that
external tools can set", where it is listed with window rules, query-derived
membership and pinned windows as mechanisms that all reduce to one predicate
layer.

## Why the window, not the child

IMP-069 proposes arbitrary metadata on the `child` (the occurrence record).
That is the wrong locus for this driver, on DEC-100's own test — does the
state differ between the contexts that hold the window?:

- A tag is set by a launcher that holds a **window id** (SL-009), not an
  occurrence handle, and does not know which cell the window landed in.
- Window rules match a **window** at arrange and never see a cell's tree
  (DEC-037/041; IMP-033). The `windows` query is per window already.
- A window in N contexts would need N immutable tree edits per tag, and a
  query would be ambiguous when the occurrences disagree.
- The window struct is already mutable state set from outside the tree
  (river sets title, app-id, size), and socket mutations already run on the
  WM thread (`call-in-wm`); a tag write is the same shape.

Per-occurrence tags remain possible later: with `child-with` (DEC-143,
landing in SL-013) a child slot is cheap to add once a use case exists. The
user has none today (2026-12-06).

## Sketch (first cut)

Purely an integration affordance. Nothing inside orrery reads attributes in
v1: window rules matching them, and the arrange-time dependency that implies,
is deferred to IMP-033.

- `window` gains one **attributes** slot: an open association from a string
  key to a value that is a string or a list of strings. Mutable, like
  `title`/`app-id`; it is a property of the window, so it lives and dies with
  it, survives every tree edit, and crosses contexts unchanged.
- The socket (REQ-020) gains a command to set and clear them. It runs on the
  WM thread like every other command (ADR-002). The wire is JSON lines
  already, so a value that may be a list is a JSON string or array; the
  `orrery` CLI can spell a list by repeating `--attribute key=value`.
- The `windows` query gains the attributes, so a picker can filter on them.
- Validation at the boundary: keys are non-empty strings; values are strings
  or lists of strings; a size bound keeps a client from filling memory.
- Out of scope: reading attributes in rules or the plan; persisting them
  across a session; per-occurrence attributes (IMP-069).

## Work surface

- `src/wm/wm.lisp` — the slot on `window`.
- `src/commands/` — the command(s), beside the other socket-facing commands.
- `src/model/control.lisp` — the query field type. Today's types are `:id`,
  `:string`, `:integer`, `:boolean`, `:ids`, `:strings`, `:objects`;
  `encode-plain-value` accepts only a string or an integer, so a value that
  may be a list needs a real encoder for the new field type (a single JSON
  object, not `:objects`' array of them).
- `src/commands/queries.lisp` — `window-item` and `defquery windows`.
- `src/session/command-table.lisp` — the parameter types a key and a value
  take, if the existing ones do not fit (`define-parameter-type`).
- The `orrery` CLI and its tests; `scripts/perturb-defaults.lisp` if a default
  binding or config variable appears (STD-001 — none is planned).

## Governance

- DEC-100 says the window struct holds only what river reports about the
  client and what orrery needs to talk to it. Attributes are a third kind:
  what the operator's tools say about the window. That needs a small DEC
  refining DEC-100 (a per-context test, not an exception), not a silent
  widening.
- REQ-020's scope widens from "list contexts and windows and invoke commands"
  to writing state, so its wording wants a revision alongside.
- SPEC-001 (WM process) describes the window record; it gains the slot and
  must say whether render, plan or arrange may read it (v1: none may).

## Open at design time

- Names. `attributes` as the record and the concept; the socket verb is a
  choice between `set-window-attributes`/`clear-window-attributes` and the
  terser `tag`/`untag`, which reads well from a shell but suggests a flat set
  rather than key/value.
- Whether `windows` always carries the attributes or only under a flag: the
  query answers one line per window for pickers, and attributes are optional
  payload.
- How a list value is spelled from the shell without a lossy separator.
- Whether a key is namespaced by convention (`doctrine.slice=SL-013`) once
  more than one integration writes them.

## Note, 2026-12-25 (SL-052)

"Nothing inside orrery reads attributes" no longer holds. The `KEY=VALUE` window designator and `windows-with-attribute` read them (DEC-456). Window rules still do not (IMP-033).
