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
| `flags` | array, optional | `{key, arg, label, on?}`; `key` is one of the flag chords, `ctrl+h` or `ctrl+o`, never a chord the kind already uses | DEC-437 |
| `refresh` | integer seconds ≥ 1, optional | reruns the source while the list is shown | DEC-438 |

A row, from a source or an actions argv, is a JSON object (DEC-435):

| Row field | Required | Renders as |
|---|---|---|
| `id` | yes: a non-empty string, unique in its list | nothing; it is the value handed to argvs, raw, and the selection is kept by it |
| `title` | no (default `id`) | title |
| `subtitle` | no | subtitle (a two-line row) |
| `mark` | no (default `note`) | lead glyph: a Tabler icon name or a `U+XXXX` codepoint; other text draws noctalia's missing-glyph skull |
| `tag` | no | right-hand tag |
| `match` | no (default title, subtitle and tag) | nothing; the text the query matches |
| `inactive` | no | inactive row |

Other fields are ignored. Every argv field must be a command noctalia can start: a non-empty array of strings whose first element is non-empty, with no NUL in any element (`luau_host.cpp:179-205`). A flag's `arg` and a row's `id` are non-empty and NUL-free, since each is appended to an argv. A request that breaks this is refused with a problem naming the field; a row that breaks it is shown inactive.

A source that runs programs or reads many files is a command, never a `defquery`, because query bodies run on the WM thread (DEC-439). The opener writes what it read (the project root, the scope) into the argvs, so a flag toggle or a refresh reruns the same argv and the project cannot change while the panel is open.

<!-- doctrine:section sec-2 -->
## Modes, keys and fetches

The rows kind has two modes, the list and the action list, and two busy states: one while Enter's lookup is out, one while a Delete runs (DEC-434, DEC-436, DEC-440). A finished state ends the flow when an action has been committed.

```mermaid
stateDiagram-v2
    [*] --> List: open (fetch rows)
    List --> List: flag key (fetch rows, supersedes) / tick (fetch rows unless one is out)
    List --> Actions: Tab on an active row (save query and selection; fetch actions for its id)
    Actions --> List: Tab or Shift+Tab (drop the actions ticket; reseed the saved query; show stored rows; fetch rows if refresh is set)
    List --> Busy: Enter on an active row, actions set (fetch actions for its id)
    Busy --> Finished: reply, first action active (run action, close)
    Busy --> List: reply empty, inactive first or failed (notify)
    List --> Deleting: Delete on an active row, delete set (run delete)
    Deleting --> List: delete done (fetch rows)
    List --> Finished: Enter on an active row, no actions (run action, close)
    Actions --> Finished: Enter on an active action (run action, close)
    List --> [*]: close
    Actions --> [*]: close
    Busy --> [*]: close (pending lookup dropped)
    Deleting --> [*]: close
```

**One input seam.** In the rows kind every captured chord and every row click goes to one dispatcher before the existing selection moves, kind handlers and defaults (`pick.luau:778-806`, `:540-543`). The dispatcher consumes every chord, including chords that do nothing in the current state and chords pressed with no row selected; nothing falls through to the other kinds' defaults. Up, down, Ctrl+P and Ctrl+N move the selection over active rows, as today, except while busy or finished.

**Keys.** On the list: Enter runs the first action, or `action` alone when there is no `actions`; Tab opens the action list; Delete runs `delete`; a flag's chord toggles it. These work on an empty list too where they need no row: a flag toggle and a refresh still fetch. Enter, Tab and Delete need an active selected row and otherwise do nothing; the dispatcher passes the selected item, or none, never an id alone, so an inactive duplicate never stands for the active row with its id. A row click is Enter on the clicked item. Entering the action list starts an empty query; in the action list the query filters actions; Enter runs the selected active action; Tab or Shift+Tab goes back, also from an empty action list; flags and Delete do nothing. A repeated key event (plugin API 57's third `onKey` argument) never toggles a flag and never repeats Enter, Tab or Delete. `plugin.toml` gains `ctrl+h` and `ctrl+o` in both panels (DEC-437); flags may use only those. Under noctalia's default keybinds both are free, and a captured chord never reaches the query input, in any kind; noctalia's input binds neither. Capture yields to the configured Cancel binding, so a user who rebinds Cancel to a flag chord loses that flag to the host; a flag chord wins over a Validate rebound to it (DEC-437 amendments).

**Busy and finished.** While busy (Enter's lookup, or a Delete) and once finished, the panel renders the input with `enabled = false` and rows without `onClick` (`declarative-ui.mdx:69`), and the dispatcher ignores every chord; an input or click callback queued before the busy render is dropped at the panel (`clicksOn()`, `view.input`), so it moves nothing. Leaving busy for the list reseeds the input with the list's query, so text the host took in meanwhile is discarded. Committing an action moves the flow to finished at once, so a second Enter, or a click queued before the host closes, cannot run a second action.

**Tickets.** Every fetch, and every Delete run, is issued with a fresh ticket, a counter unique for the life of the panel; the state records the ticket each slot expects: `rows`, `actions`, `default`, `delete`. A reply applies only if its ticket is the one its slot expects and the panel has not been reopened (`opens`). So a flag toggle A, then B, then A again issues three rows tickets and only the last applies; Tab, back, Tab on one row issues two actions tickets and only the second applies; a refresh reply after a flag toggle is dropped. A rows reply that arrives while the action list is shown is stored, not rendered, and shows on return. Starting a Delete drops an outstanding rows ticket. Delete's rows fetch is issued only after its run reports done, so it sees the list after the deletion; flags and ticks are ignored while it runs.

**Close.** `onClose` is a flow event: it invalidates every ticket and marks the flow closed, and `opens` drops replies after a reopen. The guarantee is stated in the script's own event order: an action runs only if its reply was processed before `onClose`. noctalia enqueues `onClose` behind results already queued (`plugin_panel.cpp:273-286`, `script_runtime.cpp:561-569`), so a lookup reply that was queued before the user pressed Escape can still run its action. That residue is accepted and documented in the README, with its rarer form: if the user reopens the panel before the script reaches `onClose`, that action's close also closes the new panel (`plugin_panel.cpp:399-402`). Removing it would need a host-provided open generation; this slice does not ask for one. The flow issues an action's close once.

**Starting a command.** `noctalia.runAsync` may return false and never call back (`luau_host.cpp:327-334`). The wrapper turns that into an immediate failure for the ticket: a failed `reply` for a fetch, a failed `done` for a ticketed run such as Delete, so a busy state always ends. The problem line says "could not start: ARGV". A Delete's failure is reported once, by notification: the panel's stderr toast, or Flow's notice when nothing was shown. Its reload clears the problem line, so the problem line is not used for it.

**Refresh.** When the request has `refresh`, `onOpen` calls `panel.setWantsSecondTicks(true)` and `noctalia.setUpdateInterval(refresh * 1000)`; otherwise it turns second ticks off (DEC-438). A tick fetches rows only in the list, with no rows fetch out and nothing busy. Returning from the action list fetches at once, then ticks resume (DEC-438). A successful reply clears any problem the last failure showed; if its rows equal those shown, nothing else changes. A refresh keeps the query and the flags. A rows reply keeps the selection by id in every mode but the action list (busy included); if the id is gone, the selection keeps its position, clamped. A failed refresh keeps the rows and shows the problem; the next tick retries.

**Query on return.** `ui.input` is uncontrolled: its `value` seeds a new field only (`declarative-ui.mdx:143`). Going back, or leaving busy, gives the input a fresh key seeded with the saved query, using the existing `inputs` counter (`pick.luau:94`, `:650-651`).

<!-- doctrine:section sec-3 -->
## Pure modules and the panel

DEC-388 splits the work: decisions live in leaf `lib/*.luau` modules that require nothing and are tested under `luau`; `pick.luau` keeps the panel, keys, fetching and rendering, checked by hand. DEC-440 makes the rows kind's lifecycle one such decision.

| Module | Gains | Pure contract |
|---|---|---|
| `lib/request.luau` | `actions`, `flags`, `refresh`; argv checks | `Request.merge(decoded, defaults, flagChords)`: every argv is a non-empty string array with a non-empty first element and no NUL; `flags` is an array of `{key, arg, label, on?}` with non-empty strings, `arg` NUL-free, each `key` in `flagChords` and no key twice; `refresh` an integer ≥ 1. A bad field refuses the request with a problem naming it, as today. Existing kinds' argvs get the same check. |
| `lib/rows.luau` | the source row contract | `Rows.sourceItems(stdout, decode)` takes the raw output and the decoder (noctalia's, passed in). Output whose first non-space character is not `[` is a problem; the decoder maps both `[]` and `{}` to an empty table and `null` to a hole (`luau_host.cpp:1900-1937`), so the shape is checked on the text. Elements are read by index up to the largest index present, so a `null` between rows is a hole kept as an inactive "bad row". A `null` after the last row, or a list of only `null`s, cannot be seen after decoding and is dropped; the README says so. A row whose `id` is missing, not a string, empty, holds NUL, or was already seen is kept but made inactive, tagged "bad id" or "duplicate id". `Rows.sourceRow(item)` maps the contract to the render fields; `Rows.sourceText(item)` is `match` or title, subtitle and tag. `Rows.reply(result, decode)` gives the items of a host result, or nil and a problem; a start failure reaches it as `{ started = false, argv = ARGV }`. `Rows.sourceItems` likewise returns items, or nil and a problem. `Rows.sourceItems` and `Rows.sourceText` read each row in one loop with the checks inlined: under noctalia's budget hook every Lua call and loop iteration costs about 1 µs, so calls per row, not allocation, set the cost (DEC-454). |
| `lib/rank.luau` (new) | ranking for every kind | `Rank.top(base, query, text, score, k)` returns the best `k` matches of `base`, score first and ties in base order, and the number of matches, in one pass that keeps a sorted window of `k` (DEC-454). |
| `lib/flow.luau` (new) | the rows kind's modes, tickets and effects | `Flow.open(request)` and `Flow.step(state, event)` each return the new state and a list of effects. Events: `key` (chord, repeated, the selected item or none), `query` (text), `reply` (slot, ticket, ok value or problem), `done` (slot, ticket, ok), `tick`, `close`. Effects: `fetch` (slot, ticket, argv), `run` (slot, ticket or none, argv), `close`, `notify` (text), `seed` (query text), `select` (id). `Flow.view(state)` says what to render: the mode, the items and the query to rank and draw, the hint line with flags marked when on, whether input and clicks are enabled, the problem line. |

`Flow` owns the rows kind's query, the saved list query and selected id while the action list is shown, the flags, the tickets and the mode. It holds no time and no noctalia calls, so each race in sec-2 is a test that feeds literal events: A→B→A toggles, Tab/back/Tab, a refresh reply after a flag toggle, a rows reply while the action list is shown, Enter then `close`, a slow Delete with a tick and a flag in between, `close` and reopen before a Delete is done, a fetch that cannot start, an identical successful reply after a failure, and a query matching only an inactive duplicate. `Flow` does not rank: the panel ranks over `Rows.sourceText` with `Rank.top` and passes the selected item with each key; selection moves stay in the panel. Every kind keeps only its top `MAX_ROWS` (80) matches, the rows it can draw, and the status line shows the match count `Rank.top` returns (DEC-454).

In `pick.luau`, the rows entry of `kinds` supplies `text`, `row` and `load` from `Rows`. For the rows kind, `onKey`, the row `onClick` and the input's `onChange` call one dispatcher that feeds `Flow.step` and consumes the event (sec-2), and `onClose` feeds `close`. One effect runner carries effects out: `fetch` through the existing `fetch` wrapper, extended to report start failures, `stdoutTruncated` and `timedOut`, and to tag replies with slot and ticket; `run` through `runAll`, reporting `done` for a ticketed run; `close` through `panel.close()`. A rows reply runs in two host callbacks, since each has its own budget (DEC-454): the reply callback runs `Rows.reply` only; comparing with the rows shown, keeping the selection, ranking and rendering run in a second callback after a `noctalia.runAsync({"true"}, …)` hop (about 1 ms, landing 3-4 ms later), or at once when the hop cannot start. The selection is kept by id only when its row is among the top 80 after ranking, else by position, clamped. The legacy kinds keep one callback. The rows kind appends `item.id` raw; `Destinations.designator` stays with the orrery kinds. The list height (`listPx`) grows on the first render that draws more rows, so a list that opens empty can grow, and rows that arrive during the action list grow it on return; it never shrinks while open, so the panel does not jump.

<!-- doctrine:section sec-4 -->
## Limits and a feasibility check

noctalia bounds a plugin (✓ read in its source at `454e206eb`):

- `runAsync` keeps at most 1 MiB of a command's output and cuts the rest (`luau_host.cpp:71`, `process.cpp:284`), and times a command out after 5 s by default (`luau_host.cpp:68`).
- Each call into the script gets 25 ms of CPU (`script_runtime.cpp:54`). Three overruns in a row mark the runtime unhealthy and stop it until reload (`script_runtime.cpp:1160-1185`).

A file source is the one that nears both. A peer sample found 3,823 files in this repo with hidden files, 505 to 768 KB as JSON. The host charges each whole callback (`script_runtime.cpp:50-61`), so what must fit is the callback, not a stage of it: the reply callback decodes, builds items, compares with the rows shown, keeps the selection, ranks and renders up to 80 rows; the query callback ranks and renders. The rows kind splits a reply into two callbacks (sec-3, DEC-454).

The first phase measures this in the user's session before the rest is built: a throwaway rows source at real scale, timing the complete reply callback on open and after a reload, and the complete query callback with broad and narrow matches, against the 25 ms budget. If either is over budget, the design reopens with the user (`/consult`), with these candidates: a source that caps its own rows, leaner rows (no `title` when it equals `id`), or ranking that narrows from the previous result while the query grows.

That check (headless, 3,909 rows) was over budget: open about 45 ms, a reload about 64-83 ms, a broad query about 42 ms. A spike traced the cost to the host's budget hook, which reads the thread CPU clock on every Luau interrupt (`luau_host.cpp:224`), so cost follows Lua calls and loop iterations per row. The user chose DEC-454 over these candidates: lean row code, top-80 ranking in every kind, and a rows reply in two callbacks; narrowing was not adopted. The spike measured every callback under about 13 ms at 3,900 rows with all three; open first crosses 25 ms near 9,200 rows, beyond the 1 MiB cap (about 7,100 rows of this size).

Defined behaviour at the limits:

- The host's result says whether output was cut (`stdoutTruncated`) and whether the command timed out (`timedOut`) (`luau_host.cpp:3534-3539`). Either makes the reply a failure before any rows apply, since a cut stream can still decode as a valid prefix. The problem line names the cause and the byte count.
- A reply that does not decode, or whose output does not start with `[` (sec-3), is a failure with the decode problem.
- Every kind ranks only its top `MAX_ROWS` (80) matches and draws them; the status line counts every match (DEC-454).

<!-- doctrine:section sec-5 -->
## Config migration

The two prototypes in `~/.config/orrery/projects.lisp` move onto the rows kind. This is config: no tests, no governance (PRD-003). Its reaches are stated as gaps. Each opener leaves the keymap first (`leave-keymap`, as today), builds the request as a Lisp object with vector argvs and serialises it with `com.inuoe.jzon:stringify` (a library orrery already loads; `project-registry.lisp:54-75` has the precedent), and spawns `noctalia msg panel-open orrery/picker:pick` with the JSON as one shell token (`shell-quote`). Script paths are absolute, from the config directory.

**Files (IMP-225).**

- `bin/project-files ROOT [hidden]` (config script): `fd --type f` from ROOT (`--hidden --exclude .git` with `hidden`), printed as rows `{id: absolute path, title: path relative to ROOT}`. It replaces `*project-hidden-directories*`. It remembers the hidden flag's last state in a state file, and the opener starts the flag from it (`on`).
- `find-project-file` reads the root on the WM thread. With no project root it notifies "No project root for this context" and opens nothing, as today. Otherwise it opens `{"kind":"rows", "prompt":NAME, "source":[".../project-files", ROOT], "flags":[{"key":"ctrl+h","arg":"hidden","label":"hidden"}], "actions":["orrery","--json","file-actions"], "action":["orrery","act-on-file", ROOT]}`.
- `file-actions FILE` (`defquery`, pure): action rows from `*file-actions*`. An entry may name extensions; entries for the file's extension lead, and the first row is the default. The Emacs action prefers the context's frame; "leaf in a terminal at the root" opens a terminal at ROOT prefilled with `leaf` and the relative path.
- `act-on-file ROOT FILE ACTION` runs the action. ROOT comes from the request, so "Copy relative path" uses the root captured at open (DEC-439).

**zmx sessions (IMP-211).**

- `bin/zmx-rows [--project PROJECT] [all]` (config script): `zmx list` as rows `{id: name, title: name, mark: the state's Tabler icon name, subtitle: directory and command, tag: project}`, in zmux's state order, filtered to PROJECT when given unless `all`.
- `pick-zmx-session` reads the context's project and opens with `"refresh": 2` either way. With none it lists every session and offers no `all` flag, as the prototype does. With one it passes `--project PROJECT` and opens with an `all` flag on `ctrl+o`, `"actions":["orrery","--json","zmx-actions"]` and `"action":["orrery","go-to-zmx-session"]`. `Super+a z` keeps the key; `Super+a Shift+z` retires, replaced by the flag.
- `zmx-actions NAME` (`defquery`, fixed rows): go to its window (else attach in a new terminal), attach in a new terminal, kill.
- `go-to-zmx-session NAME ACTION` dispatches. Finding the window still shells to `orrery --json windows`, the facade gap ISS-074.

The `noctalia dmenu` steps retire with this.

<!-- doctrine:section sec-6 -->
## Verification and evidence

| Witness | Mode | Behaviour to demonstrate |
|---|---|---|
| `test/request_test.luau` | VT | A rows request merges with its fields. Refused, each with a problem naming the field: a bad `actions`; an empty argv, an empty executable or a NUL in any argv; `flags` with missing parts, a NUL in `arg`, a key twice, or a key outside the flag chords (including a captured but reserved chord such as `enter`); `refresh` zero, fractional or not a number. The existing kinds' merges are unchanged. |
| `test/rows_test.luau` | VT | Source rows render as the contract says, with defaults (`title` from `id`, the default match text). Output `{}`, `null` or text not starting with `[` is a problem; `[]` is an empty list; `[null, row]` keeps the valid row and shows a bad row; `[row, null]` gives the one row. A missing, empty, non-string, NUL-holding or duplicate id gives an inactive row with its tag. Other fields are ignored. |
| `test/rank_test.luau` | VT | `Rank.top` gives the first `k` of a full stable sort (score first, then base order) over many ties and more than `k` matches; the count is every match; fewer than `k` gives all; none gives none and 0 (DEC-454). |
| `test/flow_test.luau` | VT | Each transition in the modes diagram, and each race in sec-3: A→B→A flag toggles; Tab/back/Tab; a refresh reply after a flag toggle; a rows reply during the action list; Enter with an empty, inactive-first or failed actions reply; Enter then `close` in both orders (a reply processed before `close` runs its action, the documented residue; after `close`, nothing runs); a second Enter after commit; a slow Delete with a tick and a flag in between; `close` and reopen before a Delete is done; a fetch that cannot start; an identical successful reply after a failure clears the problem; a flag on an empty list; Tab back from an empty action list; Delete in the action list; Enter, Tab and Delete with no selection, with an inactive selection, and with a query matching only an inactive duplicate. A start failure for a Delete ends the busy state with a problem. A reply marked `stdoutTruncated` or `timedOut` is a failure that applies no rows, even when its text decodes. Returning from the action list with `refresh` set fetches at once. A repeated key never toggles a flag. A tick fetches only in the list with nothing out or busy. The saved query is reseeded on return. `Flow.view` disables input and clicks while busy and finished, and marks the flags that are on. |
| Feasibility (phase 1) | VA | The complete reply callback (on open and after a reload) and the complete query callback (broad and narrow matches) timed at real scale (about 3,800 rows) in the user's session, against the 25 ms budget (sec-4); rerun on DEC-454's remedies, a rows reply timed as its two callbacks. A source just under 1 MiB lists; one over it shows the truncation problem and no rows. |
| Panel by hand: happy path | VH | In the user's session, with the migrated config: the file picker lists, Ctrl+H shows hidden files, Tab shows actions, Enter opens in Emacs, the relative copy uses the captured root. The zmx picker shows marks, refreshes as a state changes, Ctrl+O widens to all, and Enter focuses or attaches. A context with no project: the file finder notifies, the zmx picker lists all. A project whose root or name has a space and an apostrophe. Mark shown as lead glyph and as badge, for the user's pick. The existing kinds work as before. |
| Panel by hand: wiring and races | VH | With a fake source and actions that sleep before replying, and a harmless action that appends to a file: Tab and back from an empty action list restores a non-empty query and selection; typing and clicking during a slow Enter lookup change nothing, and the query is restored after; slow Enter then Escape runs no action when the reply comes after `onClose`; a flag or a tick reply never changes the action rows shown; Delete does nothing in the action list; second ticks stop on close, and a late reply does not restart polling. |

Tests are behaviour, not layout (STD-002), and time enters only as `tick` events (STD-004). Close-out runs `just gate` (unit, Luau, zero-warning lint) and `just perturb`, the default-perturbation run (POL-002). No shipped Lisp changes are expected.

<!-- doctrine:section sec-7 -->
## Code impact and governing deltas

| Path | Intent |
|---|---|
| `contrib/noctalia/picker/lib/flow.luau` | New: the rows kind's state machine (modes, tickets, effects, hint). |
| `contrib/noctalia/picker/lib/request.luau` | `actions`, `flags`, `refresh`; the captured chord set as an argument. |
| `contrib/noctalia/picker/lib/rows.luau` | Source row contract: items, row, match text. |
| `contrib/noctalia/picker/lib/rank.luau` | New: `Rank.top`, top-k ranking for every kind (DEC-454). |
| `contrib/noctalia/picker/pick.luau` | The `rows` defaults and kind, the effect runner, fetch tagging and start failures, second ticks, list height growth, query reseed. |
| `contrib/noctalia/picker/plugin.toml` | `ctrl+h` and `ctrl+o` in both panels' `capture_keys`. |
| `contrib/noctalia/picker/test/flow_test.luau` | New, with `request_test.luau` and `rows_test.luau` extended. |
| `contrib/noctalia/picker/test/rank_test.luau` | New: `Rank.top` against a full stable sort (DEC-454). |
| `contrib/noctalia/README.md` | The rows kind: request fields, row contract, the WM-thread rule for sources, a config example. |

External config deliverables (outside repository selectors): `~/.config/orrery/projects.lisp`, `~/.config/orrery/bindings.lisp`, `~/.config/orrery/bin/project-files`, `~/.config/orrery/bin/zmx-rows`. The config switch waits until the user promotes the build (memory: config must match the promoted build).

Governing deltas: DEC-434 to DEC-440 record the contract beside DEC-382, which carries a note pointing to them. No ADR or policy changes. No tech spec covers the noctalia plugin: SPEC-005 is the Lisp facade. Reconcile should therefore ask the user about a spec coverage assessment (CLAUDE.md). The follow-ups stay outside this slice: IMP-226 (preview source) and ISS-074 (the facade's `windows` query).

