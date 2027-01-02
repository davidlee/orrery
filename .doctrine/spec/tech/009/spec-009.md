# Noctalia plugins

<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

orrery draws no launcher, picker or key help of its own (DEC-223). It ships them
as two plugins for **noctalia**, the desktop shell its default keymap is written for:

- **the picker**, `orrery/picker`: a keyboard panel that lists things and runs a
  command on the one chosen;
- **key help**, `orrery/keys`: panels that show the keys of the current mode, or
  of the root keymap, and a bar widget for the focused layout and passthrough.

They live in `contrib/noctalia` and are written in Luau. They run in noctalia's
process, not in the WM (SPEC-001), and reach orrery only from outside:

```
 WM process (SPEC-001)                          noctalia
 ┌───────────────────────┐  noctalia msg      ┌────────────────────────────────┐
 │ pick-*-panel commands │  panel-open ─────▶ │ orrery/picker                  │
 │ find-project-file, …  │  (request, JSON)   │   pick.luau   panel, host calls│
 │                       │                    │   lib/*.luau  decisions        │
 │ queries and commands  │ ◀───── orrery ──── │   preview     captures (shell) │
 │                       │         CLI        ├────────────────────────────────┤
 │ queries (binds)       │ ◀───── orrery ──── │ orrery/keys                    │
 │ keymap and focused_   │ ──▶ follow ──────▶ │   follow.luau service          │
 │ container events      │  (socat stream)    │   mode.luau, root.luau panels  │
 └───────────────────────┘                    │   bar.luau    bar widget       │
                                              └────────────────────────────────┘
```

Nothing goes back to the opener: a plugin runs the orrery command itself. orrery
works without noctalia and without either plugin (REQ-047, DEC-383).

**What this spec owns.** The plugins' structure, their contracts and the host's
limits. `contrib/noctalia/README.md` is the user-facing half: the tables of
request and row fields, the keys, install, dependencies. This spec states what
those tables must keep true, and does not repeat them. The queries' and events'
fields belong to SPEC-001 § Control interface, and what a keymap or a mode is to
SPEC-006.

**Posture.** Retrospective: it describes what ships. Intended work is marked with
its backlog item.

## Structure

**One plugin per feature** (DEC-386). Each has its own id and manifest, and is
enabled on its own. They share a source directory, a test harness and the rule
below; no Luau module is shared between them.

**Decisions apart from host calls** (DEC-388; ADR-003's layering, in Luau).

| Layer | Holds | Checked by |
|---|---|---|
| `lib/*.luau`, leaf modules | what to show, which command to run, which reply counts | `test/*_test.luau`, under the `luau` CLI, in the gate |
| entry scripts (`pick.luau`, `follow.luau`, `mode.luau`, `root.luau`) | noctalia's calls, module state, drawing | `luau-compile`, and by hand |
| shell scripts (`preview`, `follow`) | programs that Luau cannot replace | `shellcheck`, and by hand |

A leaf module requires no other module and names no noctalia global: the
caller passes in what it needs, such as `noctalia.fuzzyScore`. The reason is
practical as well as structural. noctalia wants the `.luau` suffix in a `require`
and the CLI refuses it, so a module that required another could not load in both.

`picker/lib/pages.luau` is the one leaf that starts host work. It takes the host
as an argument, so its tests drive every late reply.

**Exception.** The preview's decisions (which reply counts, which image to
delete) are still closures in `pick.luau` and have no automated test. IMP-253
moves them into a leaf.

## Host limits

noctalia bounds every plugin. These are constraints on any design here. Read
from noctalia's source at `454e206eb` (v5.8.0); check them again when the
supported version moves.

| Limit | Value | What follows |
|---|---|---|
| CPU time per callback | 25 ms (100 ms at load) | see § Fitting the budget; a panel that keeps overrunning is disabled |
| `runAsync` timeout | 5 s by default, 60 s at most | the picker passes none, so a source, an action or a delete has 5 s |
| `runAsync` output | 1 MiB, then cut | a cut reply is a problem, never a short list; a larger source is paged |
| commands in flight | 8 per script, 32 in all | `runAsync` returns false and never calls back: callers must handle it |
| `readFileAsync` | 4 MiB per file, 4 in flight | pages are far smaller and read one at a time |
| a line of `runStream` | 64 KiB | bounds one `keymap` event |
| an IPC message | 64 KiB | bounds a request; bulk data goes in the source |
| captured keys | fixed in `plugin.toml` | a captured chord never reaches the query input, in any kind |
| Cancel (Escape) | kept by the host | it always closes the panel; no plugin can use it to go back |
| panel width | fixed in `plugin.toml` | a second panel, `pick-preview`, is the wide form of the same script |
| ticks | once a second, while open, on request | the shortest refresh is 1 s |
| glyphs | Tabler names or `U+XXXX` | any other text draws a missing-glyph mark |
| images | cached by path | a changed image needs a new path |
| hot reload | `.luau` only | a changed `plugin.toml` needs `noctalia msg config-reload` (ISS-066) |

### Fitting the budget

noctalia reads the thread's CPU clock on every Luau interrupt, so a loop
iteration costs about 0.3 µs and a call about 0.9 µs. In the `luau` CLI they cost
nanoseconds. **A unit test therefore says nothing about the budget**: measure in a
private headless session.

Four rules keep the picker inside it (DEC-454):

- Code that runs per row is one loop with its checks written inline.
- Ranking keeps the best 80 in one pass; it never sorts the whole list.
- A large reply takes two callbacks: one decodes, the next ranks and draws.
- A paged list is ranked in batches. Each stops after 10 ms or 3,000 rows and
  hands over to another callback.

Measured at 3,900 rows, each callback took about 13 ms or less (DEC-454). An
unpaged source reaches the output cap, near 7,100 rows, before it reaches the budget.

## The picker

### Opening

`noctalia msg panel-open orrery/picker:PANEL REQUEST` opens it. REQUEST is a
JSON object. PANEL is `pick`, or `pick-preview` when the request asks for a
preview. noctalia does not tell the script which panel it is, so **the opener must
keep the two in step**.

orrery has two openers. `picker-panel-line` writes the shell line of the shipped
`pick-*-panel` commands, and `open-picker` (`src/commands/projects.lisp`) sends
a request of its own. Each names the other in a comment. `open-picker` also
finds each program's full path, because noctalia's PATH may differ, and leaves any
mode first, so that the picker gets the keys. When a program that the request
names is missing, `open-picker` refuses it and says on screen what is missing; nothing
opens and no mode is left.

### The request

`lib/request.luau` merges the request over its kind's defaults (DEC-382). A
request for a built-in kind needs only `kind`; every field it carries overrides the
default. Every command is an **argv**: a non-empty array of strings, run without a
shell.

A request that breaks a rule is refused whole. The panel opens, names the field at
fault and runs nothing. An unknown field is ignored.

### Kinds

A kind says where its items come from, how a row reads and what a pick runs.

| Kind | Source query | Pick | Also |
|---|---|---|---|
| `window` | `windows` | `attach-window` | views: all, orphans, minimised here |
| `context` | `contexts` | `switch-context` | rename; create by name |
| `send` | `contexts`, `pads` | `move-to-context`, `send-to-pad`; carry: `carry-to-context`, `carry-to-pad` (DEC-395) | rename; create a context or a pad |
| `embed` | `contexts` | `embed-context` | rename; one embedded already is inactive |
| `tree` | `tree`, `windows` | `focus-window`; Delete: `detach-window` | folding; a match shows its ancestors |
| `rows` | any command | any command | § The rows kind |

Rules common to every kind:

- A designator is `@` and the item's id. A row that makes something passes the name
  typed. In `rows` the id is passed exactly as the source gave it.
- An **inactive** row is drawn but cannot be chosen, and the cursor passes over it.
  A choice that is impossible is shown so, not left out.
- At most 80 rows are drawn. The status line counts every match.
- The view chosen for a kind is kept across restarts, in the plugin's data directory.
- What a command prints to stderr, such as orrery's refusal, is shown as a
  notification. After a pick the panel has closed by then (IMP-213 would keep it open
  on a refusal); after a Delete or a rename it stays open and lists again.

### The rows kind

The rows kind is the picker's extension point. It lists whatever a command prints,
so a new picker is a source and an action in config, with no change to orrery
(REQ-083).
It is not one of DEC-223's extension kinds (SPEC-005): it has no registry, and its
entries are requests.

**Rows** (DEC-435). A source prints a JSON array of objects. Only `id` is required.
A row that cannot be acted on, because its id is missing, malformed or repeated, is
shown inactive with a tag that says why. It is never dropped, so an author sees
the fault. Unknown fields are ignored.

**All or nothing.** A source that fails, times out, is cut, or prints anything but
an array gives a problem and no rows, even if the part received would decode. A
failed refresh keeps the rows already shown.

**Actions** (DEC-434, DEC-436). With `actions`, a second command says what a row
offers. Tab lists the answers, Enter runs the first, and the request's one `action`
gets the row's id and then the action's id. So the default is per row, one
command dispatches, and no command line travels as data. The list is fetched each time.

**Sources are commands** (DEC-439). A source that runs programs or reads many files
is a program, never a `defquery`: a query body runs on the WM thread. The
opener resolves anything that depends on the current context, such as a project's
root, and writes it into the argvs. A refresh or a flag then repeats the same
argv, and a context change while the panel is open cannot redirect it.

`alternate` names a second command, run by Shift+Enter in place of `action`. It
excludes `actions`.

A source may change how it is fetched:

| Field | Effect | Excludes |
|---|---|---|
| `flags` | a chord toggles an argument of the source (DEC-437) | `querySource` |
| `refresh` | the source runs again every N seconds while the list shows (DEC-438) | `querySource` |
| `paged` | rows arrive as files, past the output cap | `querySource` |
| `querySource` | the query is the source's last argument; the source filters and orders, and the picker ranks nothing | `flags`, `refresh`, `paged`, `actions`, `delete` |

orrery ships one source, `bin/orrery-project-files` (DEC-468). Others are config.

### Flow of the rows kind

`lib/flow.luau` is a state machine: a state and an event give a new state and a list
of effects, which `pick.luau` carries out (DEC-440).

```mermaid
stateDiagram-v2
    [*] --> list
    list --> actions: Tab
    actions --> list: Tab
    list --> busy: Enter, with actions
    busy --> list: nothing to run
    busy --> finished: first action
    list --> finished: Enter, no actions
    actions --> finished: Enter
    list --> deleting: Delete
    deleting --> list: done, fetch again
    finished --> closed
```

Close leads to `closed` from every state. From any but `finished`, nothing was
picked, and the request's `cancel` runs as it stands (IMP-254). A second request
that takes the open panel closes the first one's flow, since noctalia then calls
`onOpen` with no `onClose`. A script that waits on `action` or `cancel` still needs
a time limit: neither runs when the request is refused, noctalia stops, or the
plugin reloads.

- **Tickets.** Each fetch takes a ticket in its slot (rows, actions, default
  action, delete). A reply counts only while its slot still awaits that ticket. A
  newer fetch, a return to the list or a close supersedes the older one.
- **The row is fixed when the key is pressed**, not when the reply arrives.
- **Busy and deleting take no input.** Only Escape works, because the host owns it.
- **A repeated key** never toggles, picks, deletes or changes list.
- **Selection** returns to its row by id after a fetch, else keeps its position.

**Paged sources** (`lib/pages.luau`). The picker makes a private directory and
passes it as the last argument. The source writes numbered pages there and prints how
many. Pages are read in order, with ids checked across all of them, and a fault in
one fails the whole fetch. The directory is removed when the fetch ends, however it ends. One
paged source runs at a time and only the newest request waits, which also keeps the
script within its 8 commands.

**Known race.** noctalia gives a script no open generation. A reply already queued
when the user presses Escape can still run its action, and if the panel was reopened
first, its close closes the new panel (DEC-440). Accepted.

### Previews

A preview follows the selection once it has rested for 0.12 s. A built-in kind
previews a window, or a box composed from the plan (a container, or a context's areas
on every output, placed as the outputs lie and each cut at its edge). A rows request
names a command that is given the row's id and answers with
a capture, an image, text, or several of them (DEC-473). A capture wins over an image
and an image over text; Ctrl+T prefers the text (QUE-017).

- A reply for a row or an opening since left is dropped.
- The picker deletes the images it made, and never one that a source named.
- No image path is used twice, because noctalia caches by path.
- The preview is optional: without `grim`, ImageMagick and `jq` the pane is empty
  and the picker works.

## Key help

`follow` subscribes to orrery's `keymap` and `focused_container` events and prints each
as a line. It
connects again when orrery restarts, with a `stopping` event in between, so help
never outlives the orrery it describes. After noctalia exits it ends at its
next write: the next event, or within seconds when no orrery is up.

For each event that tells of the keymap, `lib/help.luau` decides what should be up. A
`focused_container` event does not, so it leaves open help alone (`tellsOf`):

| Event | Panel | Binds shown |
|---|---|---|
| a mode's keymap | `mode` | that keymap's |
| `root-keys-mode` | `root` | `*root-keymap*`'s, in columns by heading |
| `*root-keymap*`, a mode in `quiet_modes`, or `stopping` | none | |

- **The latest wins.** One panel message is sent at a time. Events that arrive
  meanwhile collapse to the newest, so a quick change of mode cannot leave the wrong
  panel up.
- **The panels take no keyboard focus.** orrery goes on handling the keys.
- **Binds are read live**, by the `keymap` query, so the user's own binds show.
- **Two names are fixed in the plugin**: `*root-keymap*` and `root-keys-mode`.
  Renaming either in orrery breaks key help with no error.

**The bar widget** shows the focused layout's icon (IDE-026), or in its place, while
passthrough is on, a badge (IMP-186). It is hidden when there is neither. Its id,
`passthrough`, is older than the icon and stays, because users' bar settings name it.

**The layout icon** is that of the `focused_container` event's rule, which the service
shares over `noctalia.state`. The files in `keys/icons` are made from orrery's
`*layout-icons*` by `just layout-icons`, and a unit test fails while they differ. noctalia
colours them (`colorize`, plugin API 62). A rule with no file shows none.

**The passthrough badge.** The service shares one boolean with the widget: the
event's `passthrough`, which orrery works out from the keymap's options, so a user's own
passthrough keymap counts. Neither `quiet_modes`, the focus nor the panels bear on it, and
`stopping` hides it.

## Contract with orrery

| Used by | Queries and events | Commands |
|---|---|---|
| picker | `windows`, `contexts`, `pads`, `tree`; `plan` and `windows` in `preview` | those in § Kinds, and `rename-context` |
| key help | the `keymap` query; the `keymap` and `focused_container` events | none |

All go through the `orrery` on noctalia's PATH, except `follow`, which opens the
socket itself and finds it as the CLI does. The fields are provisional (REQ-046):
the plugins ship with orrery and are updated with it. The Luau tests read literal
replies, so a drift between a query and a plugin shows only by hand (DEC-388).

**Packaging** (DEC-383). A checkout's `contrib/noctalia` is a noctalia path source.
The flake's `noctalia-plugins` is a copy whose shell scripts have their tools wrapped
onto PATH. The Arch and Nix packages of orrery install the plugins in
`share/orrery/noctalia`. `orrery` is not wrapped, so that a plugin talks to the
session's own.

## Verification

| What to check | Evidence |
|---|---|
| Requests, rows, ranking, views, tree, destinations | `picker/test/` |
| Every transition, ticket and late reply of the rows kind | `picker/test/flow_test.luau`, `pages_test.luau` |
| Key labels, families, columns, which help is up, when the badge is, which layout is shown | `keys/test/` |
| What `open-picker` sends | `t/projects.lisp`, `t/file-actions.lisp`, `t/projects-headless.lisp` |
| Callback budget; drawing, keys, previews, the live flow | by hand, in a private headless session |

`just luau-test` runs the Luau tests and is part of `just gate`; `just lint` compiles
every `.luau` file and checks the shell scripts.

## Decisions

- Structure and packaging: DEC-383, DEC-386, DEC-388.
- Requests and kinds: DEC-382, DEC-395.
- The rows kind: DEC-434 to DEC-440, DEC-454, DEC-468.
- Previews: DEC-473.

## Concerns

- **The other kinds check replies less** (CHR-060). They run through `pick.luau`'s `fetch`,
  not the flow. A source that cannot start shows no problem, and a cut reply is caught
  only if it fails to decode. Their transitions have no automated test.
- **Some request fields are accepted and ignored** (CHR-060). `actions`, `flags` and `refresh`
  are checked on every kind but act only on `rows`. `querySource` set to false
  is refused beside the fields it excludes.
- **One set of captured keys serves every kind.** The tree's arrow keys are lost to
  the query input in all of them (IMP-231).
