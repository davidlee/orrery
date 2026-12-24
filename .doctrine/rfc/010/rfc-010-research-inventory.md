<!--
Provenance: research artefact for RFC-010 (evidence). Compiled 2026-12-25 from
four delegated read-only inventories of this repository (deepseek-flash, via
quotient), two delegated inventories of ~/dev/orrery.el and ~/dev/panopticon,
and a direct reading of ~/.config/orrery (integrations.lisp, desktop.lisp,
commands.lisp, bin/). Claims marked [verified] were re-read in source by the
author of the charter; the rest are delegate reports and should be checked
before they carry a decision. Nothing here is decided.
-->

# RFC-010 research: what exists today

Short names used below:

- **config** — the user's config, `~/.config/orrery/` (the repo's `config`
  symlink).
- **rows protocol** — the contract of the noctalia picker's generic `rows`
  kind (SL-050, DEC-434, DEC-436).
- **orrery.el** — the Emacs package at `~/dev/orrery.el`.
- **Panopticon** — the activity recorder at `~/dev/panopticon`, which also
  carries the live Firefox tab bridge (`firefox-extension/`, `firefox_host/`).

## 1. Where each integration lives

| Integration | Lives in | Discovers by | Identity | Tied to a window by |
|---|---|---|---|---|
| Windows, contexts | `src/` | WM state, `defquery` | minted 7-char id, kept across restart | — |
| Projects | `projects/`, `src/commands/projects.lisp` | declared registry, loaded off the WM thread | declared string id, durable | context attribute `project` |
| Project files | `bin/orrery-project-files`, `src/commands/file-actions.lisp` | subprocess, paged | path | — |
| zmx sessions | config `integrations.lisp`, `bin/zmx-rows` | `zmx list` subprocess | session name | window attribute `zmx`, else Ghostty title `NAME \| …` |
| Agent state | config `commands.lisp` (`blocked-p`); `zmx list` `state=` field | title suffix `\| 🔔`; or `zmx list` | — | the title itself |
| Emacs buffers, frames | orrery.el; config `bin/desktop-picker`, `desktop.lisp` | `emacsclient -e`, 5 s limit | random prefix + counter, lost on Emacs restart | frame parameter `orrery-frame` = window attribute `emacs-frame`; or a manual pair |
| Emacs role frames | config `integrations.lisp` | window attributes | attribute `emacs` = `ROLE [PROJECT-ID]` | spawn claim writes the attribute |
| Firefox tabs, history | Panopticon; config `bin/firefox-tabs` | `panopticon tabs`, `history-search` | `<session>.<uuid>`, one native connection; history ids new on every search | Foxmacs title prefix `[ff:WINDOW_ID] `, recomputed per selection |

Nothing for Firefox, Emacs buffers or zmx exists in `src/`. All three are
config prototypes or separate repositories.

## 2. Mechanisms already present

**Command table** (`src/session/command-table.lisp`) [verified]. `defcommand`,
`defquery` and `define-parameter-type` publish into one table. A parameter
type has `:parse` (runs in the socket thread) and an optional `:resolve` (runs
in the WM thread and may refuse). The `commands` query lists every entry with
its parameters' names and types. Shipped types include `window`, `context`,
`attributes`, `string`, `delta`.

**Designators.** `window` accepts `@id` or `KEY=VALUE` (an attribute match
that must find exactly one window). `context` accepts `@id`, a position, a
name, or the last tab-separated field of a picker line.

**Control socket.** One JSON line in, one out. Commands run in the WM thread
through `call-in-wm` (5 s start limit) as one rollback unit (ADR-006).
`subscribe` gives a stream: a first `snapshot`, then change events. The
snapshot carries windows and contexts with their attributes [verified:
`src/model/events.lisp:96,184`], focus, and `started` (the run's identity).

**Attributes** (SL-015). A bounded string map on each window and each context.
External tools set them with `set-window-attributes` /
`set-context-attributes`. `windows-with-attribute` finds windows by one.

**Spawn claims** (SL-052). `spawn … :attributes … :app-id …` tags the window
the spawned program opens, matched by activation token, with a pid-descent
fallback.

**Rows protocol** (`contrib/noctalia/picker`). A request names:

- `source` — an argv that prints rows `{id, title, subtitle, mark, tag, match,
  inactive}`;
- `action` — an argv run with the chosen row id appended;
- `actions` — an argv that lists `{id, title}` for a row; the action then
  gets the row id and the action id;
- `alternate`, `delete`, `flags`, `refresh`, `paged`, `preview`,
  `querySource` (re-run the source on each input).

Enter runs the first action; Tab opens the action list (DEC-434). The flow is
a pure state machine (`lib/flow.luau`). The picker has no return channel to
the command that opened it (IMP-139).

**Project library** (`projects/`, SPEC-008). `project-for-path` and
`projects-for-path` resolve a path to a project by longest root. No caller in
`src/` uses them to relate a window to a project.

**State subscribers.** `publish-state` runs at the end of each manage sequence
and calls subscribers when the snapshot differs. Consumers: socket
subscriptions and the saver. There is no general hook mechanism (DEC-223).

**Off-thread work.** The project load runs on its own thread and reports back
through the mailbox. Picker sources run as subprocesses of the picker, never
in orrery.

**Generic functions.** Five `defgeneric` forms in `src/`, all for key
designators and binding proxies. Domain objects are structs; an occurrence is
a cons `(cell . window)`.

## 3. Duplication and coupling found

1. **Three registries.** The command table (Lisp), the picker's kinds and
   their defaults (Luau, `pick.luau:65-94, 210-376`), and the config's scripts.
2. **Four action tables for the same idea.** `file-actions` + `act-on-file`
   (Lisp), `zmx-actions` + `go-to-zmx-session` (config Lisp), `actions()` in
   `bin/desktop-picker` (Python), `orrery-act` and `orrery-switch--act`
   (elisp). The Embark keymap `orrery-window-map` shares none of them.
3. **The same shape written three times:** "go to the window that shows this
   thing, else open one and tag it". `go-to-tagged-window` (zmx, Emacs roles),
   `visit-emacs-dired`, and `orrery-act`'s visit/show/bring/new.
4. **Row text built in four languages.** Lisp `:line` clauses, Luau
   `Rows.windowRow` / `contextRow`, elisp `orrery--row` and
   `orrery-switch--rows`, Python `rows()` and jq in `zmx-rows`. Context labels
   differ between elisp and Luau; elisp omits the orphan and minimised marks.
5. **Stale-target checks done by hand, outside orrery.** `bin/firefox-tabs`
   takes three snapshots around one focus. orrery.el encodes `[run, here, kind,
   id, wm, occurrence, hasLocal]` in a row key and refuses when the run or the
   current context has changed. `bin/desktop-picker` decodes that "opaque" key
   by position.
6. **Two unconnected notions of a window's project.** A context has a
   `project` attribute. orrery.el compares it with a *window* attribute
   `project` that nothing sets [verified: no writer in `src/`, config or
   orrery.el]; the launchers put the project id inside the `emacs` role string
   instead.
7. **Two notions of "agent is blocked".** The title suffix (`blocked-p`) and
   the `state=` field of `zmx list` (`zmx-rows`). The first misses agents that
   set their own title.
8. **Config reaches internals** (each a recorded gap): `orrery.wm:cell-windows`,
   `held-windows`, `attachable-windows`, `window-attributes`,
   `window-identifier`, `window-size`, `seat-history`, `current-seat`,
   `restore-item`; `orrery.commands::app-windows`, `focused-window`,
   `restorable-occurrences`, `tree`; `orrery.model:occurrence-window`,
   `cycle-after`, `nanoid` (ISS-074, IMP-211).
9. **Composite actions are client-side and not atomic.** orrery.el's "bring"
   is attach, re-read, focus, re-read, verify, and returns partial steps.

## 4. Governance that bears on the design

| Record | Status | Bearing |
|---|---|---|
| ADR-002 | accepted | One WM thread owns state. External discovery and actions must not run there. |
| ADR-003 | accepted | Pure decisions below, thin appliers above. Rule matching must be a pure decision. |
| ADR-006 | accepted | A command is a transaction over WM state. A step in another program is outside it. |
| DEC-223 | accepted | Six extension kinds; "a kind beyond the six needs a new decision"; no hook machinery. |
| PRD-003, SPEC-005 | draft | "An extension point is a name, not a hook." "Prototype in config, promote what works." |
| RFC-001 | open | "Share a vocabulary, not an engine." Identity and occurrence differ. |
| SPEC-008 | draft | Projects have durable ids; relations are declared, mutual, not transitive; consumers own policy. |
| DEC-434, DEC-436 | accepted | Enter runs the first action, Tab lists them; the action gets row id then action id. |
| IMP-033 | open | Window rules: one matcher for style now and placement later; the model never reads app-id or title. |
| IMP-049 | open | Most-recently-used traversal as filters over the seat's occurrence history. |
| IMP-130 | open | Command naming and argument conventions; nothing is marked stable until it lands. |
| IDE-020 | open | Per-window activity signals (agent state, urgency) from outside the tree. |
| IDE-041 | open | Project model: declared resource associations, URL prefixes, evidence with provenance. |
| IDE-042, IMP-211, IMP-238 | started | The Emacs, zmx and Firefox prototypes this RFC generalises. |
| IMP-017 | open | Commands callable from any thread. |

**Terminology clash.** DEC-223 uses *kind* for an extension-point kind. The
picker uses *kind* for a picker mode. The charter therefore says *type* for a
type of thing.

## 5. Facts about the external owners

**Panopticon tab bridge.** Synchronous, one request per connection, 2 s limit.
No change feed on the live path. Tab handles survive a move between Firefox
windows but not a reconnect. A timed-out focus may already have taken effect.
The design excludes a general browser command channel: no close, move or
open-URL. The only durable key is the URL, and the exposed URL is redacted
(query and fragment removed).

**Emacs.** Authoritative for buffers and their display. Can be absent or busy.
Ids last one Emacs session.

**zmx.** `zmx list` prints `key=value` fields per session, including `name`,
`project`, `state`, `cwd`, `cmd`. A session can exist with no terminal
attached.
