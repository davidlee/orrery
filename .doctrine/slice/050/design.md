<!-- doctrine:section sec-1 -->
## The rows kind and its request

The picker (`contrib/noctalia/picker`) gains one generic kind, `rows`, beside `window`, `context`, `send`, `embed` and `tree`. orrery ships the mechanism, and config supplies the content: the commands that list rows and act on them (PRD-003, DEC-386). A request still needs only its kind plus overrides (DEC-382); `rows` has defaults for `prompt` ("Pick") and nothing else, so a rows request names at least `source` and `action`.

```mermaid
flowchart LR
    Key["Key in config (Super+a f)"] --> Opener["defcommand opener (WM thread: reads root, no I/O)"]
    Opener -->|"noctalia msg panel-open orrery/picker:pick JSON"| Panel["pick.luau, rows kind"]
    Panel -->|"source ++ flags on"| Source["source: config script → JSON rows"]
    Panel -->|"actions ++ [row.id]"| Actions["actions: query or script → JSON rows"]
    Panel -->|"action ++ [row.id, action.id]"| Act["action: defcommand (spawns, focuses, copies)"]
```

| Request field | Type | Meaning | Decision |
|---|---|---|---|
| `kind` | `"rows"` | this kind | DEC-382 |
| `prompt` | string | header text | DEC-382 |
| `source` | argv | prints a JSON array of rows; run with the args of the flags that are on appended | DEC-435, DEC-437 |
| `action` | argv | run with the row id, and the action id when `actions` is set | DEC-436 |
| `actions` | argv, optional | run with the row id appended; prints action rows | DEC-436 |
| `delete` | argv, optional | run with the row id on Delete; the panel stays open and lists again | DEC-436 |
| `flags` | array, optional | `{key, arg, label, on?}`; `key` must be a captured chord | DEC-437 |
| `refresh` | integer seconds ≥ 1, optional | reruns the source while the list is shown | DEC-438 |

A row, from a source or an actions argv, is a JSON object (DEC-435):

| Row field | Required | Renders as |
|---|---|---|
| `id` | yes: a non-empty string, unique in its list | nothing; it is the value handed to argvs, raw, and the selection is kept by it |
| `title` | no (default `id`) | title |
| `subtitle` | no | subtitle (a two-line row) |
| `mark` | no | lead glyph (the hand check also shows it as a badge; the user picks) |
| `tag` | no | right-hand tag |
| `match` | no (default title, subtitle and tag) | nothing; the text the query matches |
| `inactive` | no | inactive row |

Other fields are ignored. A source that runs programs or reads many files is a command, never a `defquery`, because query bodies run on the WM thread (DEC-439). The opener writes what it read (the project root, the scope) into the argvs, so a flag toggle or a refresh reruns the same argv and the project cannot change while the panel is open.

<!-- doctrine:section sec-2 -->
## Modes, keys and fetches

The rows kind has two modes, the list and the action list, and one busy state while Enter's lookup is out (DEC-434, DEC-440).

```mermaid
stateDiagram-v2
    [*] --> List: open (fetch rows)
    List --> List: flag key (fetch rows, supersedes) / refresh tick (fetch rows unless one is out) / Delete (run, fetch rows)
    List --> Actions: Tab (fetch actions for the selected id)
    Actions --> List: Tab or Shift+Tab (drop the actions ticket; restore query; fetch rows if refresh is set)
    List --> Busy: Enter with actions set (fetch actions for the selected id)
    Busy --> [*]: reply, first action active (run action, close)
    Busy --> List: reply empty, inactive first or failed (notify)
    List --> [*]: Enter without actions (run action, close)
    Actions --> [*]: Enter on an active action (run action, close)
    List --> [*]: Escape (noctalia closes)
    Actions --> [*]: Escape
    Busy --> [*]: Escape (pending lookup dropped)
```

**Keys.** On the list: up, down, Ctrl+P and Ctrl+N move; Enter runs the first action, or `action` alone when there is no `actions`; Tab opens the action list; Delete runs `delete`; a flag's chord toggles it. In the action list: the same moves; the query filters actions; Enter runs the selected action; Tab or Shift+Tab goes back; flags and Delete do nothing. While busy, every key but Escape does nothing. Escape is noctalia's Cancel and always closes the panel (`plugin_panel.cpp:104-108`). A repeated key event (plugin API 57's third `onKey` argument) never toggles a flag and never repeats Enter or Tab. `plugin.toml` gains `ctrl+h` and `ctrl+a` in both panels (DEC-437).

**Tickets.** Every fetch is issued with a fresh ticket, a counter unique for the life of the panel, and the state records the ticket each slot expects: `rows`, `actions`, `default`. A reply applies only if its ticket is the one its slot expects and the panel has not been reopened (`opens`). So a flag toggle A, then B, then A again issues three rows tickets and only the last applies; Tab, back, Tab on one row issues two actions tickets and only the second applies. A rows reply that arrives while the action list is shown is stored, not rendered, and shows on return. Closing bumps `opens`, so nothing pending runs after dismissal.

**Captured, not re-read.** Tab and Enter capture the selected row's id when pressed. The action list's actions belong to that id; the busy lookup runs the first action for that id.

**Starting a command.** `noctalia.runAsync` may return false and never call back (`luau_host.cpp:327-334`). The fetch wrapper turns that into an immediate failed reply for the ticket, with the problem line "could not start: ARGV".

**Refresh.** When the request has `refresh`, `onOpen` calls `panel.setWantsSecondTicks(true)` and `noctalia.setUpdateInterval(refresh * 1000)`; otherwise it turns second ticks off (DEC-438). `update()` fetches rows unless a rows fetch is out or the action list is shown. A reply equal to the rows shown changes nothing. A refresh keeps the query, the flags and the selection by id; if the id is gone, the selection keeps its position, clamped. A failed refresh keeps the rows and shows the problem; the next tick retries.

**Query on return.** `ui.input` is uncontrolled: its `value` seeds a new field only (`declarative-ui.mdx:143`). Going back gives the input a fresh key seeded with the list's query, using the existing `inputs` counter (`pick.luau:94`, `:650-651`).

<!-- doctrine:section sec-3 -->
## Pure modules and the panel

DEC-388 splits the work: decisions live in leaf `lib/*.luau` modules that require nothing and are tested under `luau`; `pick.luau` keeps the panel, keys, fetching and rendering, checked by hand. DEC-440 makes the rows kind's lifecycle one such decision.

| Module | Gains | Pure contract |
|---|---|---|
| `lib/request.luau` | `actions`, `flags`, `refresh` | `Request.merge(decoded, defaults, captured)`: `actions` a string array; `flags` an array of `{key, arg, label, on?}` with non-empty strings, each `key` in `captured` and no key twice; `refresh` an integer ≥ 1. A bad field refuses the request with a problem naming it, as today. |
| `lib/rows.luau` | the source row contract | `Rows.sourceItems(value)`: a non-array is a problem; each element becomes an item, and one whose `id` is missing, not a string, empty, or already seen is kept but made inactive with the tag "bad id" or "duplicate id". `Rows.sourceRow(item)` maps the contract to the render fields; `Rows.sourceText(item)` is `match` or title, subtitle and tag. |
| `lib/flow.luau` (new) | the rows kind's modes, tickets and effects | `Flow.open(request)` and `Flow.step(state, event)` each return the new state and a list of effects. Events: `key` (chord, repeated, selected id), `reply` (slot, ticket, ok value or problem), `tick`. Effects: `fetch` (slot, ticket, argv), `run` (argv), `close`, `notify` (text), `seed` (query text). `Flow.hint(state)` is the hint line, flags marked when on. |

`Flow` holds no time and no noctalia calls, so each race in DEC-440 is a test that feeds literal events: A→B→A toggles, Tab/back/Tab, a refresh reply after a flag toggle, a rows reply while the action list is shown, Enter then Escape, a fetch that cannot start. `Flow` does not rank or select: the panel passes the selected id with each key, and ranking stays where it is (`pick.luau:399-421`) over `Rows.sourceText`.

In `pick.luau`, the rows entry of `kinds` supplies `text`, `row` and `load` from `Rows`, and a `keys` table that hands every rows chord to `Flow.step`. One effect runner carries effects out: `fetch` through the existing `fetch` wrapper (extended to report a start failure and to tag replies with slot and ticket), `run` through `runAll`, `close` through `panel.close()`. The rows kind appends `item.id` raw; `Destinations.designator` stays with the orrery kinds. The list height (`listPx`, fixed when the first reply arrives) is recomputed when a rows reply grows the list, so a list that opens empty can grow; it never shrinks while open, so the panel does not jump.

<!-- doctrine:section sec-4 -->
## Limits and a feasibility check

noctalia bounds a plugin (✓ read in its source at `454e206eb`):

- `runAsync` keeps at most 1 MiB of a command's output and cuts the rest (`luau_host.cpp:71`, `process.cpp:284`), and times a command out after 5 s by default (`luau_host.cpp:68`).
- Each call into the script gets 25 ms of CPU (`script_runtime.cpp:54`). Three overruns in a row mark the runtime unhealthy and stop it until reload (`script_runtime.cpp:1160-1185`).

A file source is the one that nears both. A peer sample found 3,823 files in this repo with hidden files, 505 to 768 KB as JSON. Decoding that and scoring every row with `fuzzyScore` on each keystroke both run inside one call.

The first phase measures this in the user's session before the rest is built: a throwaway rows source at real scale, timing decode on open and ranking per keystroke against the 25 ms budget. If either is over budget, the design reopens with the user (`/consult`), with these candidates: a source that caps its own rows, leaner rows (no `title` when it equals `id`), or ranking that narrows from the previous result while the query grows.

Defined behaviour at the limits:

- A reply that does not decode shows the problem line with the decode error and the output's byte count; a count of 1,048,576 marks a source cut at the cap.
- A command that times out is a failed reply for its ticket.
- The rows kind draws at most `MAX_ROWS` (80) rows, as every kind does.

<!-- doctrine:section sec-5 -->
## Config migration

The two prototypes in `~/.config/orrery/projects.lisp` move onto the rows kind. This is config: no tests, no governance (PRD-003). Its reaches are stated as gaps. Openers build the request with `com.inuoe.jzon:stringify`, a library orrery already loads, and spawn `noctalia msg panel-open orrery/picker:pick JSON`.

**Files (IMP-225).**

- `bin/project-files ROOT [hidden]` (config script): `fd --type f` from ROOT (`--hidden --exclude .git` with `hidden`), printed as rows `{id: absolute path, title: path relative to ROOT}`. It replaces `*project-hidden-directories*`.
- `find-project-file` reads the root on the WM thread and opens `{"kind":"rows", "prompt":NAME, "source":[".../project-files", ROOT], "flags":[{"key":"ctrl+h","arg":"hidden","label":"hidden"}], "actions":["orrery","--json","file-actions"], "action":["orrery","act-on-file", ROOT]}`.
- `file-actions FILE` (`defquery`, pure): action rows from `*file-actions*`, chosen by the file's extension; the first is the default.
- `act-on-file ROOT FILE ACTION` runs the action. ROOT comes from the request, so "Copy relative path" uses the root captured at open (DEC-439).

**zmx sessions (IMP-211).**

- `bin/zmx-rows PROJECT [all]` (config script): `zmx list` as rows `{id: name, title: name, mark: state glyph, subtitle: directory and command, tag: project}`, in zmux's state order, filtered to PROJECT unless `all`.
- `pick-zmx-session` opens with `"refresh": 2`, an `all` flag on `ctrl+a`, `"actions":["orrery","--json","zmx-actions"]` and `"action":["orrery","go-to-zmx-session"]`. `Super+a z` keeps the key; `Super+a Shift+z` retires, replaced by the flag.
- `zmx-actions NAME` (`defquery`, fixed rows): go to its window (else attach in a new terminal), attach in a new terminal, kill.
- `go-to-zmx-session NAME ACTION` dispatches. Finding the window still shells to `orrery --json windows`, the facade gap ISS-074.

The `noctalia dmenu` steps retire with this.

<!-- doctrine:section sec-6 -->
## Verification and evidence

| Witness | Mode | Behaviour to demonstrate |
|---|---|---|
| `test/request_test.luau` | VT | A rows request merges with its fields. A bad `actions`, `flags` (missing parts, an uncaptured key, a key twice) or `refresh` (zero, fractional, not a number) refuses with a problem naming the field. The existing kinds' merges are unchanged. |
| `test/rows_test.luau` | VT | Source rows render as the contract says, with defaults (`title` from `id`, the default match text). A non-array is a problem. A missing, empty, non-string or duplicate id gives an inactive row with its tag. Other fields are ignored. |
| `test/flow_test.luau` | VT | Each transition in the modes diagram, and each race: A→B→A flag toggles apply only the last reply; Tab/back/Tab applies only the second actions reply; a refresh reply after a flag toggle is dropped; a rows reply during the action list shows on return; Enter with an empty, inactive-first or failed actions reply notifies and stays; Escape (close) drops a pending Enter; a fetch that cannot start is a failed reply. A repeated key never toggles a flag. A tick fetches only in the list with nothing out. The query is reseeded on return. The hint marks the flags that are on. |
| Feasibility (phase 1) | VA | Decode and per-keystroke ranking timed at real scale (about 3,800 rows) in the user's session, against the 25 ms budget, as in the limits section. |
| Panel by hand | VH | In the user's session, with the migrated config: the file picker lists, Ctrl+H shows hidden files, Tab shows actions, Enter opens in Emacs, the relative copy uses the captured root. The zmx picker shows marks, refreshes as a state changes, Ctrl+A widens to all, and Enter focuses or attaches. Mark shown as lead glyph and as badge, for the user's pick. The existing kinds work as before. Second ticks stop when the panel closes. |

Tests are behaviour, not layout (STD-002), and time enters only as `tick` events (STD-004). Close-out runs `just gate` (unit, Luau, zero-warning lint) and `just perturb`, the default-perturbation run (POL-002). No shipped Lisp changes are expected.

<!-- doctrine:section sec-7 -->
## Code impact and governing deltas

| Path | Intent |
|---|---|
| `contrib/noctalia/picker/lib/flow.luau` | New: the rows kind's state machine (modes, tickets, effects, hint). |
| `contrib/noctalia/picker/lib/request.luau` | `actions`, `flags`, `refresh`; the captured chord set as an argument. |
| `contrib/noctalia/picker/lib/rows.luau` | Source row contract: items, row, match text. |
| `contrib/noctalia/picker/pick.luau` | The `rows` defaults and kind, the effect runner, fetch tagging and start failures, second ticks, list height growth, query reseed. |
| `contrib/noctalia/picker/plugin.toml` | `ctrl+h` and `ctrl+a` in both panels' `capture_keys`. |
| `contrib/noctalia/picker/test/flow_test.luau` | New, with `request_test.luau` and `rows_test.luau` extended. |
| `contrib/noctalia/README.md` | The rows kind: request fields, row contract, the WM-thread rule for sources, a config example. |

External config deliverables (outside repository selectors): `~/.config/orrery/projects.lisp`, `~/.config/orrery/bindings.lisp`, `~/.config/orrery/bin/project-files`, `~/.config/orrery/bin/zmx-rows`. The config switch waits until the user promotes the build (memory: config must match the promoted build).

Governing deltas: DEC-434 to DEC-440 record the contract beside DEC-382, which carries a note pointing to them. No ADR or policy changes. No tech spec covers the noctalia plugin: SPEC-005 is the Lisp facade. Reconcile should therefore ask the user about a spec coverage assessment (CLAUDE.md). The follow-ups stay outside this slice: IMP-226 (preview source) and ISS-074 (the facade's `windows` query).

