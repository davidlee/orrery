# Picker rows kind: any command's rows, flag keys, an action list per row, and refresh

## User Impact

orrery's noctalia picker (`contrib/noctalia/picker`) can list the rows of any
command that prints JSON, not only orrery's own windows, contexts and tree.
A config command (or script) feeds it, and a config `defcommand` acts on the chosen row.
In one panel, the user can:

- fuzzy-find a row and press Enter to run its default action;
- press Tab to see what can be done with the selected row, and choose one;
- press a key (e.g. Ctrl+H) that lists the rows again with a flag, such as
  hidden files;
- watch the list change while the panel is open (`refresh`), such as zmx
  session states.

This replaces the two `noctalia dmenu` trips of the config prototypes for
IMP-225 (project file finder) and IMP-211 (zmx session picker).

## Context

Settled with the user in preflight, 2026-12-23:

- **Where a kind lives: one generic kind, built into orrery's picker.** Config
  supplies the content (queries and commands). Not a kind per use (two kinds
  would duplicate the mechanism; zmx is one user's tool). Not a config-side
  plugin (it would `require` the picker's `lib/` across two noctalia sources,
  and fork `pick.luau`).
- **Projects in orrery proper do not change this.** If projects are promoted,
  `project-files` becomes a shipped query and a `files` kind can be a
  `DEFAULTS` entry over this kind (as DEC-382 gives `window`, `context`). So
  the row contract uses plain fields, the same whether config or orrery
  produces the row.
- **The action list is a second source, fetched for the selected row on Tab.**
  The request names an argv; the picker appends the row's value. A zmx source
  returns a fixed list; a file source returns what fits the file. Lazy, not
  carried on each row (thousands of file rows).
- **Preview is a separate, later slice** (per-row preview source: capture,
  image or text). This slice must not foreclose it: the preview source is the
  same "argv + selected row's value" shape.

What exists (evidence, `contrib/noctalia/picker/pick.luau`):

- A request may override a kind's `source`, `action`, `delete`, `prompt`,
  `preview` (`lib/request.luau` `merge`, DEC-382).
- A kind is a Luau table: `text`, `row`, `views`, `keys`, `load`, `lookup`
  (`pick.luau:178`).
- `act` appends `Destinations.designator(item)`, which is `@id` or a create
  row's name: orrery-object specific.
- `refetch()` reruns lookup and source, keeping the selection by id.
- `capture_keys` in `plugin.toml` fixes the chords the panel receives.

## Scope & Objectives

1. **Rows kind.** A request kind (name to settle in design, e.g. `rows`) whose
   items come from any source argv printing a JSON array. A documented row
   contract: a value handed to actions, a title, optional subtitle and mark;
   what the query matches. The action gets the row's value, not `@id`.
2. **Action list.** A request field naming an actions argv. Tab on a row runs
   it with the row's value appended and shows the returned rows in the same
   panel; Tab or Shift+Tab returns to the list (Escape closes the panel).
   Choosing one runs the action argv with the row's value and the action's
   value; Enter on the list runs the first action (DEC-434, DEC-436).
3. **Flag keys.** A request field mapping a chord to an extra source argument;
   pressing it toggles the argument and lists the rows again. The chord must be
   in `capture_keys`.
4. **Refresh.** A request field `refresh` (seconds): while open, rerun the
   source on a timer, keeping the selection, and leaving an open action list
   alone.
5. **Docs.** `contrib/noctalia/README.md` documents the kind, its request
   fields and the row contract, with a config example.
6. **Config prototypes move onto it** (config, not shipped; no tests per
   PRD-003): `find-project-file` / `act-on-file` and `pick-zmx-session` /
   `go-to-zmx-session` in `~/.config/orrery/projects.lisp` use the rows kind.
   Sources that run programs are config scripts, not queries (DEC-439); the
   opener writes the project root into the request, which removes IMP-225's
   stale-root gap.

## Non-Goals

- **Preview source** (zmx window capture or scrollback, file text or image):
  the second slice (IMP-226).
- **zmx or file content shipped in orrery.** No zmx query, no `project-files`
  query, no file actions in orrery's defaults.
- **Promoting projects into orrery** (registry, roots): its own item.
- **Exporting the `windows` query to `orrery-user`** (the facade gap
  `go-to-zmx-session` shells around, ISS-070 kind): a small separate item.
- **Session → window by app id** (zmux IDE-006): config may open terminals
  with `--class`, but nothing here depends on it.
- Moving the existing window, context and tree kinds onto the rows kind.

## Summary

Affected surface (coarse; design fixes the exact set):

- `contrib/noctalia/picker/pick.luau`: the kind, the action stack, flag keys,
  the refresh timer.
- `contrib/noctalia/picker/lib/*.luau`: pure helpers (row reading, request
  merge for the new fields), with `test/*_test.luau`.
- `contrib/noctalia/picker/plugin.toml`: `capture_keys` gains `ctrl+h` and
  `ctrl+o` (DEC-437), in both panels.
- `contrib/noctalia/README.md`: the kind's documentation.
- `~/.config/orrery/projects.lisp`: the prototypes, moved (config, unshipped).

Risks and unknowns:

- Settled in design: flag chords are a fixed set (DEC-437); Escape cannot be
  captured, so going back is Tab (DEC-434).
- Fuzzy ranking over ~3,700 rows (this repo's files with `.doctrine`): the
  panel shows at most `MAX_ROWS` (80) but scores every item per keystroke.
  Speed unmeasured.
- Overlapping fetches: settled by tickets (DEC-440).
- runAsync's 1 MiB output cap and 25 ms callback budget at file scale (notes).

Verification intent:

- Pure helpers tested by `test/*_test.luau` (row contract, request fields,
  flag toggling, action-stack transitions) per STD-002 (behaviour, not shape).
- A headless noctalia run (memory `mem.pattern.noctalia.private-headless-session`)
  or the user's session shows: rows from a fake source, Tab → actions → choose,
  a flag key relisting, and refresh updating a row; VH (verified by the user)
  in the live session for the two config pickers.
- POL-002: the default-perturbation run stays green (nothing shipped in Lisp
  should change, but the gate runs).

## Follow-Ups

- Second slice: per-row preview source (capture / image / text), and moving
  the window and context kinds' preview onto it.
- Backlog: export the `windows` query (and the parameter types, ISS-070) to
  `orrery-user`.
- IMP-211 remainder: a stable per-session app id or `--class` (zmux IDE-006),
  so that finding a session's window covers pi. This slice furnishes the rest in
  config: the all-sessions flag (replacing the second scope key), attach in a
  new terminal, and kill as actions.
