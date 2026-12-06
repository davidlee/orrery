<!-- doctrine:section sec-overview -->
## Overview

SL-011 gives orrery an external interface: a Unix socket that takes one JSON
request per connection, and a small `orrery` program that speaks it. It
discharges REQ-020 (control and query from external programs) in the form
QUE-002 settled.

The slice builds four things, bottom up:

```
L5 commands   (defcommand switch-context ((context context)) "…" …)
              (defquery contexts () "…" (:fields …) (:line …) …)
                      │ register at load
L4 session    *command-table*  ◀── defcommand, defquery, define-parameter-type
              control socket server: accept ─▶ read line ─▶ answer ─▶ write, close
                      │ call-in-wm (ADR-002)
L2 wm         refuse at the sites that refuse; window-by-id; context-by-id
L1 model      pure: refusal · table value · parameter parsers ·
              line ─▶ request ─▶ call | request-error · outcome ─▶ reply ─▶ line

bin/orrery    sh + jq + socat; knows no command
```

One request, end to end:

```
client                 socket thread (L4, calls L1)            WM thread
──────                 ────────────────────────────            ─────────
{"cmd":"switch-context","args":["@k3x9abc"]}
        ───────────▶   read line (≤ 64 kB, 1 s)
                       parse-request      → request
                       validate-request   → call (entry + parsed args)
                       call-in-wm ────────────────────────▶    perform-call:
                                                                 resolve @id → context
                                                                 funcall, collecting warnings
                       outcome ◀───────────────────────────    → outcome
                       outcome-reply → {"ok":null}
        ◀───────────   write line (1 s), close
```

Anything that fails before `call-in-wm` never reaches the WM thread (DEC-013).

Terms used here, added to the glossary at reconcile: a **request** is the line
a client sends; a **reply** is the line it gets back; a **query** is a named
function that reads WM state and returns items; the **command table** holds
every command and query the socket can reach; a **designator** is the text
that names a context or a window in an argument.

<!-- doctrine:section sec-boundaries -->
## Boundaries and sequencing

### Scope

In: the command table and the conversion of existing commands to it; typed
refusals; three queries; the socket server; `bin/orrery`; `jzon`, `socat` and
`jq` in the flake.

Out, with their homes: the state feed and its events (IMP-008); `focus-window`
by id (IMP-065); key targets with arguments (IMP-019, which can read the same
table); relative values (IMP-056); lock handling (RSK-007); `orrery.el`.

Key bindings are untouched: a binding target stays a symbol that the WM
`funcall`s. `defcommand` expands to the same `defun` as before, so no binding
and no test of a command's behaviour changes.

### Sequencing

Each step ends green and is useful to the next. The plan owns the phases; this
is the dependency order.

```
1 model      refusal, table, parsers, request/reply logic, jzon      pure tests only
2 table      defcommand, defquery, define-parameter-type;            commands converted;
             refuse at refusing sites; exit-session refuses           behaviour tests unchanged
3 queries    window-by-id, context-by-id, contexts/windows/commands
4 server     socket, deadlines, main wiring                           ASM-003 tested here
5 client     bin/orrery, flake, headless round trip, perturbation row
6 live       README, river init, the REQ-020 pipeline by hand (VH)
```

Step 2 is the largest edit and is mechanical: about 60 definitions change
their first line.

<!-- doctrine:section sec-wire -->
## The wire

Governed by DEC-109, DEC-112, DEC-119.

### Request

One JSON object on one line, at most 64 kB:

| key | type | required | meaning |
|---|---|---|---|
| `cmd` | string | yes | the name of a command or query, e.g. `"switch-context"` |
| `args` | array of strings or integers | no (default `[]`) | positional arguments |
| `lines` | boolean | no (default `false`) | for a query: reply with picker lines |

Any other key, a missing `cmd`, or a value of the wrong JSON type is
`malformed`. Strictness is deliberate: a misspelt key fails loudly.

### Reply

One JSON object on one line; then the server closes the connection.

```
{"ok":null}                                        a command that ran and did not refuse
{"ok":null,"warnings":["the window is now in no context."]}
{"ok":[{…},{…}]}                                   a query: an array of items
{"ok":["@k3x9abc\t1\tmail","@m2p8rst\t2\t"]}       a query with "lines":true
{"err":"refused","message":"\"zz\" names no context of this WM."}
```

### Error names

`err` is one of these; `message` is for a person and promises nothing.

| name | raised where | meaning |
|---|---|---|
| `too-long` | socket thread | the line exceeds the limit |
| `malformed` | socket thread | not JSON, or not a request |
| `unknown-command` | socket thread | no entry has that name |
| `bad-arguments` | socket thread | wrong count, or an argument its type cannot parse; the message names the parameter |
| `refused` | WM thread | a designator's resolution refused (the command was not called), or the command refused |
| `failed` | WM thread | the command signalled an error, or left by a non-local exit |
| `no-answer` | socket thread | the WM thread did not start the call within 5 s |
| `not-running` | socket thread | no WM is running |
| `internal` | socket thread | a fault in the server itself |

### What `ok` acknowledges

`ok` means the entry's function ran on the WM thread and signalled no refusal
(DEC-110 point 5). It does not acknowledge what river does later in the manage
sequence. A command therefore checks, inside its own body, everything it can.
`exit-session` is the case in hand: today it sets a flag, and the protocol
version check runs later in `send-exit-session`. It gains the check itself:

```lisp
(defcommand exit-session ()
  "…"
  (if (exit-session-supported-p *wm*)
      (request-exit *wm*)
      (refuse "river_window_manager_v1 is version ~D here, and exit_session is ~
               since ~D: the session stays up." …)))
```

`send-exit-session` keeps its check as a guard, through the same predicate.

### What `refused` promises

Two cases, with different strength (RV-047 F-7):

- A refusal while resolving an argument: the command was not called. This the
  server guarantees.
- A refusal from the command: the command says it did not do what was asked.
  The server cannot undo what a command changed before it refused. The author
  contract, stated in `defcommand`'s docstring and the README: check, then
  change; call `refuse` only before the first change. orrery's own commands
  keep it, and their tests assert state is unchanged after a refusal. A user's
  command that breaks it is that command's bug; the wire makes no rollback
  promise.

<!-- doctrine:section sec-table -->
## The command table

Governed by DEC-110, DEC-111.

### Current behaviour

Commands are `defun`s in `orrery.commands`, among helpers. Nothing lists them
or knows their parameters. A keymap holds symbols.

### Definitions

```lisp
(defcommand focus-next ()
  "Focus the next window in tree order."
  (focus-in-tree-order :next))

(defcommand switch-context ((context context))
  "Switch to the context CONTEXT names. …"
  …)

(defcommand move-window (&optional (window window (focused-window))
                                   (destination context (current-context))
                                   (source context (current-context)))
  "Move WINDOW from the context SOURCE to the context DESTINATION. …"
  …)
```

A parameter is `(name type)`; after `&optional` it is `(name type default)`.
No other lambda-list keyword is accepted: a function that needs `&rest` or an
untyped parameter stays a `defun`, and is thereby not exposed. A parameter
whose type is not defined is an error when the form is compiled.

`defcommand` expands to:

- the `defun`, with the types stripped: `(defun move-window (&optional (window
  (focused-window)) …) "…" …)`;
- a registration: name, kind `:command`, parameters (name, type, optional or
  not), docstring.

`defquery` is the same plus two clauses, described under Queries.

Types are defined once each:

```lisp
(define-parameter-type context
  :parse   #'parse-context-designator          ; pure, L1, socket thread
  :resolve (lambda (designator) …))            ; WM thread; may refuse
```

### The table as a value (L1)

```
table        entries by wire name, and parameter types by name
entry        name (symbol), kind, parameters, documentation, function,
             and for a query: fields, line
parameter    name, type name, optional-p

table-add-entry table entry → table      signals on a clash (below)
table-add-type  table type  → table
find-entry      table "switch-context" → entry or NIL
```

The functions are pure and return a new table; `*command-table*` in the
session is the only place one is stored, and the three defining macros are its
only writers.

### Generations (RV-047 F-4)

A table value is never changed; a definition publishes a new one with a single
`setf`. Three rules keep what the socket lists, checks and calls the same:

- **An entry holds the function object**, not the symbol. Schema and callable
  are published together. A key binding still calls through the symbol, so a
  plain `defun` over a command's name changes what keys call and not what the
  socket calls; use `defcommand` to redefine a command.
- **A request reads the table once.** The server is given a function that
  returns the current table (by default, one that reads `*command-table*`; a
  test passes one that returns its fixture). `answer` calls it once, and that
  value serves lookup, validation and the call.
- **`perform-call` binds `*serving-table*`** to that value around the call.
  The `commands` query reads it, so it lists exactly the generation that
  dispatched it, for a fixture table as for the live one.

A definition expands in this order: check that the new entry may be added
(signals on a clash, before anything changes); `defun`; publish. A rejected
definition leaves the previous function and the previous entry.

**Writers are serialised.** The init file loads on the main thread while a
slynk REPL may be evaluating definitions, so two definitions can overlap. All
three defining macros run check, `defun` and publish inside one session-level
mutex, the definition lock. Without it, two writers could each build a table
from the same old value and one would overwrite the other, or a clash check
could pass against a table that is replaced before the publish. Readers take
no lock: a request reads the global once.

The `defun` therefore sits inside a `with-…` form, not at top level, and SBCL
then warns of an undefined function at a later caller in the same file (the
reviewer compiled this cold; a plain `(let () (defun …))` warns too). So the
expansion declares the function at top level first:

```lisp
(progn
  (declaim (ftype function move-window))
  (with-definition-lock
    (check-entry …)
    (defun move-window (…) "…" …)
    (publish-entry …)))
```

The reviewer's control with a top-level `ftype` proclamation compiled without
warnings. The gate for the first converted command is a cold compile (empty
fasl cache) of a file that defines a command and calls it directly, with zero
warnings (POL-001).

`main` starts the socket before it loads the init file. That is safe under
these rules: a command the init file defines is reachable from the next
request.

The wire name is the symbol's name in lower case. Adding an entry whose wire
name belongs to a different symbol, or to an entry of the other kind, is an
error at definition (DEC-109: commands and queries share one namespace).
Re-evaluating a definition replaces its own entry, so redefinition at the REPL
works as it does for `defun`.

A user's init file may use `defcommand`; such a command is exposed like any
other, which is the extension seam DEC-019 describes.

### What converts

| stays `defun` | why |
|---|---|
| helpers (`focused-window`, `edit-focused-window`, `resolve-context`, …) | not commands |
| `focus`, `move`, `split`, `group` (take a side) | no `side` type yet; their 16 nullary forms convert |
| `set-rule`, `cycle-rule`, `move-edge`, `set-style`, `enter-keymap` | parameters with no wire type yet |

Everything else in `commands.lisp` that a key can bind converts, including the
24 commands `define-side-commands` generates (the macro changes once). The
context commands gain typed parameters: `switch-context`, `rename-context
((name string) &optional (context context …))`, `close-context`,
`attach-window`, `detach-window`, `move-window`.

<!-- doctrine:section sec-arguments -->
## Arguments

Governed by DEC-112.

An argument has two steps, on two threads:

```
"@k3x9abc\t1\tmail"  ──parse (socket thread, pure)──▶  (:id "k3x9abc")
                     ──resolve (WM thread)──────────▶  #<context>   or refuse
```

### Parsing

| type | accepts | parsed value |
|---|---|---|
| `context` | `"@ID"` | `(:id "ID")` |
| | a string of digits, or a JSON integer ≥ 1 | the integer (a position) |
| | any other non-empty string | the string (a name) |
| `window` | `"@ID"` only | `(:id "ID")` |
| `string` | any string | the string, whole |

The two designator types read only the text before the first tab, so a picker
line is a valid argument. `string` does not split. Anything else is
`bad-arguments`, naming the parameter: `window: expected @id, got "foot"`.

### Resolving

- `(:id …)` becomes the live object through `context-by-id` or `window-by-id`.
  An id that names nothing is a refusal, and the command is not called.
- A position or a name passes through unchanged: the command's own
  `find-context` reads it, as it does for a REPL caller. So DEC-103 holds on
  the socket as elsewhere: `switch-context` with a new name makes a context,
  and every other context command refuses a name no context has.
- An omitted optional argument is omitted from the call; the `defun`'s default
  form supplies it.

Because an `@id` never falls through to the name branch, a picked line can
never create a context. The round trip of an unnamed context is therefore
safe: its line is `@m2p8rst<TAB>2<TAB>`, and if that context has been
collected by the time the line comes back, the reply is `refused`.

Known limits, accepted in DEC-112: a context whose name is all digits or
starts with `@` is reachable only by id or position.

### Lookups

`window-by-id (wm id)` sits beside `window-of` in `src/wm/wm.lisp`: a search
over `wm-windows` (DEC-086), finding only windows that satisfy `attachable-p`
(adopted and open).
`context-by-id (wm id)` sits beside `find-context`. Ids are compared with
`equal` (DEC-090).

<!-- doctrine:section sec-outcomes -->
## Refusals, warnings and outcomes

Governed by DEC-110.

### Current behaviour

A command that cannot do what was asked calls `warn` and returns NIL. Two
warnings in `src/wm/context.lisp` mean something else: the work was done, and
there is a consequence to know about ("the window is now in no context.").

### Target behaviour

`refusal` is a condition, a subclass of `simple-warning`, in the model.
`(refuse control &rest arguments)` signals it as `warn` would and returns NIL.
At a key or the REPL nothing changes: a refusal is a warning.

Sites that become `refuse`:

| site | text |
|---|---|
| `commands.lisp` `unresolved-context` | names no context |
| `context.lisp` `name-context` (two) | name taken; name not a non-empty string |
| `context.lisp` attach | not an adopted, open window |
| `context.lisp` move | not in the source context |
| `context.lisp` remove | the last context cannot be removed |
| `exit-session` | protocol too old |

Sites that stay `warn`: the two orphaning notes, and anything not a command's
answer.

`perform-call` (L1, pure apart from the function it calls) runs on the WM
thread:

```
perform-call call → outcome
  collect every warning signalled, muffling it        (the client gets the text)
  resolve each parsed argument
  unless a refusal was collected: apply the entry's function
  outcome = (:refused texts)                 any refusal
          | (:done value warnings)           otherwise
```

An error is not caught here: `call-in-wm` already carries it to the socket
thread, where it becomes `failed`. `no-answer` and `not-running` are mapped
there too.

### A call that leaves without returning (RV-047 F-2)

`call-in-wm` signals its caller only when the function returns or signals a
serious condition. A non-local exit past it, such as the `skip-event` restart
chosen in the debugger or invoked by a handler, skips the signal: the WM
carries on and the caller waits for ever. Today that strands a REPL caller;
with one socket thread it would stop the socket. SPEC-001 already notes the
gap.

`call-in-wm` changes: the posted closure settles its outcome in the cleanup of
an `unwind-protect`. If the function neither returned nor signalled, the
outcome is a new error, `call-unwound`, signalled in the caller like any
other. The socket maps it to `failed`. This is a fix to `call-in-wm` for every
caller, not a socket feature.

`outcome-reply` (L1) turns an outcome into reply data. For a command the value
is always null. Several refusals join into one message, one per line.

Tests required by the pre-pass: a detach that orphans a window replies `ok`
with one warning and the window is detached; each of orrery's own refusing
commands replies `refused` with state unchanged (the author contract in § The
wire; the server does not enforce it).

<!-- doctrine:section sec-queries -->
## Queries

Governed by DEC-117, DEC-119.

A query's body returns a list of plists. Its two clauses say how an item is
encoded, so no encoder guesses whether NIL means false, null or empty:

```lisp
(defquery windows ()
  "Every adopted, open window."
  (:fields (id :id) (app-id :string) (title :string)
           (focused :boolean) (contexts :ids))
  (:line id app-id title)
  (mapcar #'window-item (attachable-windows *wm*)))
```

| field type | JSON | in a line |
|---|---|---|
| `:id` | string | `@` then the id |
| `:string` | string, or null for NIL | the text, or empty |
| `:integer` | number | digits |
| `:boolean` | true / false | not used in lines |
| `:ids`, `:strings`, `:objects` | array | not used in lines |

A key is the field's name in snake_case (`app-id` → `app_id`). A line is the
`:line` fields joined by tabs; a tab, newline or other control character
inside a value becomes a space, so one item is always one physical line.

### The three queries

| query | fields | line |
|---|---|---|
| `contexts`, in sequence order | `id`, `position`, `name`, `current`, `windows` (ids) | `@id`, position, name |
| `windows`, adopted and open | `id`, `app_id`, `title`, `focused`, `contexts` (ids; empty for an orphan) | `@id`, app id, title |
| `commands`, the table by name | `name`, `kind`, `parameters` (objects: `name`, `type`, `optional`), `doc` (the whole docstring), `summary` (its first line) | name, kind, summary |

`contexts` and `windows` live in `src/commands/queries.lisp`; each is a thin
gather over existing readers (`context-sequence`, `window-contexts`,
`focused-window`). `focused` is true for the window the primary seat focuses.
`commands` lives in the session, beside the table it reads; its line starts
with the name, since an entry has no id.

Queries run through the same path as commands, on the WM thread (ADR-002: no
direct reads), and take parameters the same way; none of the three has any.

<!-- doctrine:section sec-server -->
## The socket server

Governed by DEC-121; ASM-003 is tested here.

### Lifecycle

```lisp
(start-control-socket &key path (table #'current-command-table)) → server, or NIL after a report
;; TABLE is a function of no arguments that returns the table for one request
(stop-control-socket server)
```

`main` calls `start-control-socket` after `start`, inside
`call-reporting-failure`, and `stop-control-socket` after the WM thread ends.
`start` does not open a socket. The server is a value that its starter holds;
there is no global server.

Start, in order; any failure is reported and the session runs without a socket:

```
1 path     $ORRERY_SOCKET, else $XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.sock
           (default-socket-path is a pure function of the three values)
           longer than 107 bytes, or a character outside the path grammar (§ The client) → fail
2 parent   owned by the user, mode 0700 → else fail
3 bind     PATH exists, whatever it is → bind fails; report it, naming the file and
           the command that removes it; nothing is touched
           else: record the new file's device and inode
4 chmod 0600, listen
5 start the accept thread
```

orrery never removes a file it finds at the path (RV-047 F-1; the user chose
this over reclaiming). No check made through a path can prove, against another
process of the same user, that a file is ours and dead: a connect probe, a
lock file and an identity record were each shown to leave a case where a live
socket is unlinked. `bind` needs no such proof. The kernel refuses it when the
path exists, so it is also the exclusive claim between two orrerys that start
at once; there is no lock file.

The cost is on the crash path. orrery removes its socket at a clean stop, but
a crash leaves the file, and the next start then runs without a socket until
the file is removed by hand. The report gives the exact command. The launcher
`scripts/session` does not remove it either: run a second time in a live
session, it would delete the running orrery's socket.

Each step that acquires something registers its release, and a failure at any
later step runs the releases in reverse before the report (RV-047 F-5):

| acquired | released by |
|---|---|
| the listener and its file (step 3) | unlink PATH if it is still ours, then close the listener |
| the thread (step 5) | stop, below |

So a start that fails after `bind` leaves no file, and a second start in the
same process can succeed.

Stop, in order:

```
1 mark the server stopping        admission ends: no connection is accepted after this;
                                  a request already handed to call-in-wm is not cancelled
2 unlink PATH if it is still ours  the listener is still open
3 wake the accept thread
4 join it, at most the larger of 2 s and the read and write deadlines together
5 not settled:  shut down the connection being served; the serving thread closes it
6 close the listener                → T if settled; NIL and a report if not
```

Step 5 shuts the connection down instead of closing it: the descriptor belongs
to the serving thread, and a close from here could hit a number the kernel has
already reused.

"Still ours" means the path's device and inode equal those recorded at `bind`.
If something has replaced the file since, it is left alone. The unlink comes
straight after admission ends, so no new client finds the path during the
join (RV-048 F-1). The listener stays
open until after the check and the unlink, in stop and in a failed start's
rollback alike (RV-047 F-1). While it is open, its file keeps its inode even
when something removes the path, so a replacement bound there cannot carry the
recorded identity. Closed first, the inode can be freed and reused by the
replacement, which would then pass the check and be unlinked. This check and the
unlink are two steps, so a program that deletes orrery's live socket and binds
the path between them would lose its file. Start has the same gap between `bind`
and the `lstat` that records the new file's identity: a program that replaces
the path there has its file recorded, and unlinked at stop. These two gaps are
the accepted residual:
never unlinking at stop would leave a file after every clean exit, and the
other party has to remove a live endpoint first.

The thread can outlast the join only inside `call-in-wm`, in one of two
states (RV-047 F-5):

- **Pending**: posted, not yet started. Stop does not withdraw it. It starts
  within `call-in-wm`'s 5 s and runs, or is abandoned by that timeout. So a
  command may run after stop has returned NIL; stop's report says a request
  was still in flight.
- **Started**: it runs to its end; with `call-unwound` (§ Refusals, warnings
  and outcomes) that end always comes once the WM thread moves on or ends.

In both, the client's connection is closed, so it gets no reply and the client
program reports that the request may still run. The endpoint is gone at once,
so no client can connect to a server that is stopping. `main` stops the server
only after the WM thread has ended, when `call-in-wm` returns `not-running`
promptly; the unsettled case belongs to a manual stop with the WM alive.

### Serving

One thread; one connection at a time:

```
loop  accept                     NIL (interrupted) → again; stopping → leave
      read one line              1 s deadline; over 64 kB → too-long
      answer                     parse, validate (L1) → call-in-wm → outcome → reply
      write the reply            1 s deadline
      close
```

`answer` is the one place conditions become error names. Any other fault while
serving is caught, answered `internal` if the connection still takes it, and
the loop goes on. A client that stops reading, or never writes, costs the
others at most its deadline.

Three bounds, named separately: `*read-deadline*` (1 s), `*write-deadline*`
(1 s), and `call-in-wm`'s timeout (5 s for the WM thread to *start* the call).
A call that has started is waited for without limit, as `call-in-wm` does for
every caller; a command that hangs the WM thread has hung the session already.
Stop waits for the thread for the larger of 2 s and the two deadlines together
(`join-bound`), so a client that costs only its deadlines is not reported in
flight.

### Assumptions to settle in the first server phase

- ASM-003: a thread blocked in `socket-accept` wakes on `shutdown(2)` or a
  connect-to-self. The test stops the server idle, and with a silent client
  connected.
- Which call gives the deadline on a stream read and write, and the owner and
  mode of a directory: `sb-posix` where it has them, an alien call
  where it does not. None is in use in the repo today.

### Lock state

RSK-007: a request that arrives while the session is locked runs. No code
here; the risk records it.



<!-- doctrine:section sec-cli -->
## The client

Governed by DEC-119.

`bin/orrery` is a shell script over `jq` (build the request, print the reply)
and `socat` (the socket). It knows no command, query, type or line format, and
stays under 50 lines; a feature that needs more replaces it.

```
orrery NAME [ARG…]         query: one line per item      command: prints nothing
orrery --json NAME [ARG…]  the value of "ok", as JSON
orrery NAME [ARG…] -       the final "-" is replaced by one line read from stdin
```

| exit | when | stderr |
|---|---|---|
| 0 | `ok` | each warning, one per line |
| 1 | `err` | `ERR: MESSAGE`, the reply's `err` name and its `message` |
| 1 | `-` given and stdin is at end of input (picker cancelled) | nothing; no request is sent |
| 2 | no socket, or no reply within the wait | what failed; for a missing reply, that the request may still run |

Without `--json` the client sends `"lines":true` and prints each string of
`ok`. Arguments go as JSON strings, exactly as typed; the server's parameter
types do all interpretation.

### Transport (RV-047 F-3)

`socat` by default gives up 0.5 s after its input ends, which is sooner than a
valid reply can take: the server allows 1 s to read, 5 s for the WM thread to
start the call, and 1 s to write. The client therefore sets the wait
explicitly, with `wait` from `$ORRERY_TIMEOUT`, default 10 s, and applies it
to both phases. `wait` has a small grammar: one to four digits, optionally a
point and one to three digits (`10`, `2.5`), with a value greater than zero
and at most 3600. The client checks the text itself and exits 2 before
connecting on anything else. `timeout` and `socat` read 0, `inf` and an
overflowing literal such as `1e309` as "no limit"; the grammar admits none of
them. There is no unbounded mode.

```
timeout "$wait" socat -t "$wait" - "UNIX-CONNECT:$socket"
```

`-t` covers the wait for a reply after the request is sent. It does not cover
`connect`, which blocks when the server's listen queue is full (one worker,
busy with a slow call, and clients queueing). `timeout` (coreutils) bounds the
whole exchange, connect included. The server closes the connection after its
reply, so a normal call returns at once; the wait is only reached when no
reply comes. In that case the client exits 2 and says the request may still
run, since a call handed to the WM thread is not cancelled.

`socat` reads `,` and `!!` in an address as syntax. Rather than quote per
transport, the path grammar is restricted at both ends: a socket path may
contain only letters, digits, and `/ . _ - + @`. The server refuses to start
on any other path (step 1 of start), and the client refuses to connect to one.
The default path is built from `$XDG_RUNTIME_DIR` and `$WAYLAND_DISPLAY`; with
their usual values (`/run/user/1000`, `wayland-1`) it qualifies. If either
holds a character outside the grammar, the server reports that and runs
without a socket, like any other start failure.

### Installed form (RV-047 F-6)

DEC-119 promises `jq` and `socat` as wrapped runtime dependencies; a picker
started by the compositor does not have the dev shell's PATH. The flake gains
a package, `orrery-cli`, built with `writeShellApplication` from `bin/orrery`
with `runtimeInputs = [ jq socat coreutils ]`. That is the entry point clients invoke.
`writeShellApplication` also runs `shellcheck` at build, so the script is
linted where it is packaged; `just lint` builds it. Tests in the dev shell run
`bin/orrery` directly, and one check runs the packaged program with PATH
emptied of `jq` and `socat`.

REQ-020's acceptance, as shipped:

```
orrery contexts | noctalia dmenu | orrery switch-context -
orrery windows  | noctalia dmenu | orrery attach-window -
```

`socat` and `jq` also join the flake's dev shell, for the tests.

Outside the repo: `~/.config/river/init` exports `ORRERY_SOCKET` to the
systemd user environment, and `orrery-cli` is installed into the user's
profile. Both are noted in the README and done by hand for the live check.

<!-- doctrine:section sec-code-impact -->
## Code impact

| path | change |
|---|---|
| `src/model/control.lisp` (new) | `refusal`, `refuse`; table, entry, parameter, type; `*serving-table*`; parsers; `parse-request`, `validate-request`, `perform-call`, `outcome-reply`, item and line encoding; `request-error` |
| `src/session/command-table.lisp` (new) | `*command-table*`, the definition lock, `defcommand`, `defquery`, `define-parameter-type`, the `string` type, the `commands` query |
| `src/session/control.lisp` (new) | `default-socket-path`, `start-control-socket`, `stop-control-socket`, the accept loop, `answer` |
| `src/session/main.lisp` | start and stop the socket |
| `src/session/session.lisp` | `call-in-wm` settles on unwind; `call-unwound` |
| `src/commands/commands.lisp` | commands become `defcommand`; `context` and `window` types; `unresolved-context` refuses; `exit-session` refuses |
| `src/commands/queries.lisp` (new) | `contexts`, `windows` |
| `src/wm/context.lisp` | refusing sites call `refuse`; `context-by-id` |
| `src/wm/wm.lisp` | `window-by-id`; `exit-session-supported-p` |
| `src/packages.lisp` | exports at each layer; the facade exports `defcommand`, `defquery`, `refuse`, `start-control-socket`, `stop-control-socket` |
| `orrery.asd`, `flake.nix` | `com.inuoe.jzon`; `socat`, `jq` in the dev shell; the `orrery-cli` package |
| `bin/orrery` (new) | the client |
| `justfile` | lint builds `orrery-cli` (which runs `shellcheck`) |
| `scripts/perturb-defaults.lisp` | rows for the deadlines and the line limit |
| `t/control.lisp` (new) | pure tests |
| `t/control-headless.lisp` (new), `t/fixtures/` | socket round trips; `with-control-socket` |
| `t/layers.lisp` | the facade's export list |
| `t/shutdown.lisp` | `call-in-wm` settles when the call unwinds; `call-unwound` |
| `t/cold-cache.lisp` | a file of `define-parameter-type`, `defcommand` and `defquery` compiles on a cold cache without warnings |
| `t/commands.lisp`, `t/context.lisp` | commands and context operations refuse with typed refusals |
| `t/session-script.lisp` | the session's socket at a path of its own (ISS-015) |
| `README.md` | the socket, the client, the river init line |

No change: `src/wm/bindings.lisp`, the keymaps, `scripts/layers.lisp` (no new
layer).

Design improvement taken on the way: `refuse` gives the six refusing sites one
name for what they do. Not taken, and left to its item: IMP-017 (commands
callable from any thread) could wrap `defcommand`'s function in `call-in-wm`
in one place now that there is one place; that changes what a command is for
REPL callers and is out of scope.

<!-- doctrine:section sec-verification -->
## Verification

Decisions are tested as pure functions; the socket gets a few round trips
(STD-002, and the user's standing preference for a thin end-to-end layer).

### Pure (`t/control.lisp`), over a table built in the test

- `parse-request`: a good request; each malformed shape (not JSON, not an
  object, no `cmd`, unknown key, wrong types, trailing content) → `malformed`.
- `validate-request`: unknown name; too few and too many arguments; each
  type's accepted and rejected forms; a designator reads only the first tab
  field and `string` reads all of it; omitted optionals.
- Table: a clash between two symbols, and between a command and a query, is an
  error, and leaves the previous function and entry; redefinition replaces.
- Writers (F-4): two definitions made to overlap (the second started while
  the first is held between its check and its publish) both appear in the
  table afterwards; two that clash leave exactly one, and the loser's symbol
  unchanged.
- Generations (F-4): with a fixture table, `commands` lists exactly the names
  dispatch accepts; after a live redefinition the next request lists, checks
  and calls the new definition.
- `call-in-wm` (F-2): a function that leaves through an outer restart gives
  its caller `call-unwound`, and a later call is served.
- `exit-session` (F-8), with `*exit-session-since*` bound by the test above
  and at the manager's version: unsupported → refused, and no exit is
  requested on the WM; supported → the exit is requested.
- `perform-call`: done; done with a warning; refused (function not called when
  resolution refuses); an error passes through.
- `outcome-reply` and encoding: each field type, NIL as null, snake_case keys;
  a line with a tab and a newline in a title is one line; `:id` gets `@`.
- `defcommand` / `defquery` expansion: the function is callable as before; the
  entry has the declared parameters; an undefined type fails at compile time.
  A file that defines a command and calls it directly compiles from a cold
  fasl cache with zero warnings.
- `default-socket-path` for each combination of the three values.

### Headless (`t/control-headless.lisp`), each on its own path (STD-001)

- `contexts` lists the contexts; `switch-context` by `@id` switches; the
  current flag follows.
- Round trip (pre-pass): take an unnamed context's line, let the context be
  collected, send the line: `refused`, and no context was created.
- A detach that orphans a window: `ok` with a warning.
- A malformed line gets `malformed`, and the next request is served.
- The socket's mode is 0600.
- An existing path is never touched (F-1). Each of these makes the start fail
  with a report naming the file, and leaves the file as it was: a regular
  file; a socket nobody listens on; a socket bound but not yet listening; a
  live listener, which still accepts afterwards. Two starts at once on a free
  path: exactly one succeeds.
- A start forced to fail after `bind` leaves no file, and a start in the same
  process then succeeds (F-5).
- Stop unlinks the path; when the file was replaced after `bind` (a different
  inode), stop leaves the replacement, and it still accepts. Replaced while
  the server's listener is still open (path removed, a new listener bound
  there before stop): stop leaves it, and it still accepts; so does a
  failed start's rollback after the same replacement (F-1). The test records
  that the replacement's inode differs from the one recorded at `bind`.
- Stop while idle and with a silent client: the thread ends, the file is gone
  (ASM-003). Stop during a call the WM thread has started: the file is gone at
  once, stop reports the thread unsettled, and the thread ends when the call
  does. Stop during a call posted but not started (the WM thread held): stop
  reports unsettled; when the WM thread is released within the start timeout
  the command runs; held past it, the command never runs (F-5).
- Write deadline, under real back-pressure (F-5): a reply larger than the
  socket's send buffer, to a client that never reads, is abandoned at the
  deadline and the next client is served. The test first shows the reply does
  not fit the buffer.
- A request that leaves through `skip-event` replies `failed`, and a second
  client is served while the WM is still alive (F-2).
- `bin/orrery`: lines, `--json`, `-` from stdin, exit 1 on `err`, exit 2 with
  no socket; a reply delayed past `socat`'s default 0.5 s is still printed; no
  reply within `ORRERY_TIMEOUT` exits 2 (F-3); with the listen queue full,
  the client still exits 2 within its wait; `ORRERY_TIMEOUT` of `0`, `-1`, `inf`,
  `1e309`, `3601` or `abc` exits 2 without connecting; a path outside the grammar is
  refused by server and client.
- The packaged `orrery-cli` runs with a PATH that has neither `jq` nor `socat`
  (F-6).
- The session-script tests (`t/session-script.lisp`) set `ORRERY_SOCKET` to a
  path in their own directory, so no test binds in the user's runtime
  directory (ISS-015).

### Gates

`just test`, `just lint` (zero warnings, POL-001; builds `orrery-cli`), `just
integration`, the perturbation run (POL-002) with its new rows.

### By hand (VH)

In the live session: `orrery contexts | noctalia dmenu | orrery
switch-context -`, a cancelled picker, and the time of one `orrery contexts`
call (DEC-119's latency figures are unmeasured for `socat`).


<!-- doctrine:section sec-governance -->
## Governance changes for reconcile

Named here, written at reconcile through revisions:

| target | change |
|---|---|
| REQ-020 | acceptance criteria name the queries and the pipeline with `-`; status off `pending` |
| REQ-027 AC3 | "mailbox and gate are the only shared state": the socket thread also reads the command table. Each table value is immutable, the global is replaced by one `setf`, and a request reads it once; state the exception or the wording |
| REQ-028, SPEC-001 | `call-in-wm` gains a fourth outcome, `call-unwound`; SPEC-001's note on the gap closes |
| PRD-002 | add request, reply, query, command table, designator, refusal; note that `cmd` is the wire key for both kinds |
| PRD-001 | OQ-6 closes; § External control names the mechanism |
| SPEC-001 | a control-interface section |
| DEC-090 | the id format is now an external promise |
| DEC-103 | the pull form of attach exists; refusals are typed |
| IMP-056 | body still says opt-in and 0700; relative values remain |
| IMP-060 | done by this slice |

## Decisions and open questions

Decided with the user, 2026-12-06: DEC-109 (wire), DEC-110 (command table,
refusals, what `ok` acknowledges), DEC-111 (layering), DEC-112 (arguments),
DEC-117 (queries), DEC-118 (jzon), DEC-119 (client), DEC-121 (server).
`inq-lock`: record on RSK-007 only.

Chosen in drafting, within those decisions:

- `defquery`'s `:fields` and `:line` clauses, and the field types.
- Parse and resolve as two steps of a parameter type; the types live in the
  table.
- The server is a value held by its starter, not a global.
- Unknown request keys are `malformed`.
- A cancelled picker exits 1 without sending.

Changed by review RV-047 (2026-12-06): orrery never removes a file it finds at the socket path;
`bind` is the exclusive claim and there is no lock file (F-1, the user's
choice, amends DEC-121); definitions are serialised by a lock (F-4); the client bounds
connect as well as the reply (F-3); a pending call is not cancelled by stop
(F-5); `call-in-wm` settles on
unwind (F-2); the client sets its wait and the path grammar is restricted
(F-3, amends DEC-119 and DEC-121); table generations (F-4); rollback on a
failed start and the stop sequence (F-5, amends DEC-121); the `orrery-cli`
package (F-6); what `refused` promises (F-7, amends DEC-110); the
`exit-session` test (F-8).

Open, to settle in implementation: ASM-003 and the SBCL calls for
deadlines and directory mode (§ The socket server); jzon's exact mapping for
null and empty arrays (verify at first use; the field types isolate it in one
function); measured client latency.

