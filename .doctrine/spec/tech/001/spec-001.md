# SPEC-001: orrery WM process

orrery is an SBCL process that connects to river as a Wayland window manager
(ADR-001). A dedicated window-manager thread (the *WM thread*) receives river's
events and owns the live session state. A REPL thread asks it to do work by
posting a function to a queue and asking river for a manage sequence.

river controls when orrery can act. In a *manage sequence*, orrery handles work
such as adding windows, proposing sizes and changing focus. In a *render
sequence*, orrery applies the current plan to position and show windows and
draw chrome such as rings, shared tab bars, window titles and folded strips. Each sequence
ends with a reply to river.

This spec covers the process and those protocol boundaries. SPEC-002 describes
how the arrangement engine derives a plan from a layout tree. Seats and key
bindings are the subject of a planned input spec (IMP-034). The product goals
are in PRD-001, and PRD-002 defines the project terms.

## The WM thread and the mailbox

During a session the WM thread owns the live state (ADR-002, REQ-027). The
thread waits for events in `wl_display_dispatch`. Off-thread callers use
`call-in-wm` for work on live state. The thread guard on `presented-cell`,
`current-seat` and `fresh-plan` points callers to `call-in-wm` if they call a
guarded function from another thread.

Two objects coordinate with callers. The *mailbox* is a queue protected by a
mutex. Each manage sequence drains it with `drain`: it runs the items present
when it starts, in arrival order, one at a time, each leaving the mailbox as it
starts, so an item that unwinds loses only itself. When an item's run leaves
abnormally with items still queued, the drain requests another sequence,
unless the sequence started `:stopped`. The *gate* protects sends
from other threads against connection teardown. Closing it waits for a sender
already inside and excludes later senders.

- `refresh` sends `manage_dirty` and flushes the connection through the gate.
  river schedules a manage sequence so orrery can lay out the windows again.
  `refresh` returns after the send.
- An off-thread `call-in-wm` posts a message and requests a manage sequence.
  It returns the function's values or signals the function's error in the
  caller. Each message has a claim shared by the caller and the WM thread.
  If the caller claims it first on timeout, it abandons the function and
  receives `no-answer`. A pending call that sees the gate close
  receives `not-running`. Once the WM thread claims the message, the caller
  waits for its outcome (REQ-028). A function that leaves without returning
  or signalling, for example through `skip-event`, settles the call as
  `call-unwound` in the caller.
- A `call-in-wm` made on the WM thread calls the function directly. Code that
  needs a manage sequence must already be in one on this path.

Some facade readers, including `wm-windows` and `wm-area`, have no thread
guard. Use them through `call-in-wm`. The mailbox and gate coordinate
ordinary handoffs. Startup, shutdown and synchronous replies also involve
shared lifecycle or per-call state. See [Concerns](#concerns) for the scope
of the ownership rule.

## Manage sequence

The `manage_start` event opens a sequence. orrery runs these steps in the
normal path, then sends `manage_finish`. See [Shutdown](#shutdown) for the
stop path.

0. Settle the restore (`settle-restore`): when the WM holds a saved state,
   the hold is released and no stop was requested, build it and install it
   (SL-017 design § Restore).
1. Drain the mailbox. REPL changes and key-bound commands can affect
   later steps in this sequence.
2. Reap closed windows, then adopt new ones, unless the WM is held for a
   restore. An adoption right after a restore is quiet: it places the windows
   that opened while no orrery ran without taking the focus. Clear their chrome, every cell's
   stale plan and their tree entries before destroying the window and node proxies.
   Drop the closed windows from each seat's focus history. Insert new
   windows into the current context's tree and give each the primary seat's focus as it
   arrives. Mark each tiled and ask it to omit client decorations.
3. Reconcile key bindings, xkb seats and layer-shell seats, then reap removed
   seats. Dependent binding objects are released before their seat proxy.
4. Build and store a plan for each shown cell, then propose sizes from each
   tier of the display.
5. Send focus changes. The final step uses the focus after commands, window
   closures and adoption. It suppresses repeat requests for the same focus,
   allowing a layer surface to keep the keyboard while orrery's focus is
   unchanged (IMP-039).

Every sequence, however it ends and in every stop phase, calls
`publish-state` in the cleanup of an `unwind-protect` around the whole
sequence. It builds an immutable snapshot and, when it differs from the last
one published, hands each state subscriber `(old new)`. Nothing is published
while a restore is unsettled. `publish-state` signals nothing.

Subscriber contract: a subscriber is added and removed on the WM thread, or
given to `start :subscribers`; one added after a publish is called once with
`(nil last)`. It returns at once, does no I/O, and reads only the snapshot. A
signalled failure is contained and reported. It must not exit nonlocally
(`throw`, `go`, `return-from`, or a restart): that skips the later
subscribers, and during an unwinding step it replaces the error being
unwound. This is a documented limit (QUE-010).

A binding press queues work for the seat whose binding fired. river
schedules a manage sequence after the press (DEC-009). REPL callers can use
`call-in-wm` to apply a change inside a manage sequence.

### The cell and its plans

Each context has one cell (one output until IMP-004; DEC-093), and
`presented-cell` reads the current context's. A cell holds the layout tree, the stored plan, the
insertion hint for the next new window and its minter. `edit-tree` is the
single path for replacing the tree. `make-cell` and `edit-tree`, the only
writers of the tree, stamp ids on containers that lack one (SPEC-002).
`announce-window` gives each new window an id from the same minter
(DEC-092). The cell replaces its stored plan on replanning and
clears it when removing closed windows.

Both the stored plan and a command's fresh plan use `plan-inputs`. It
supplies the first sized output's area, the primary seat's effective focus
history and the current style. A command evaluates a fresh plan on demand
to see earlier edits in the same mailbox batch. That evaluation leaves the
stored plan and river untouched (DEC-032). ADR-005 defines the future
one-cell-per-context-and-output model (IMP-003, IMP-004).

### Shown cells, tiers and the active cell

More than one cell can be on display. The pinned context is stored outside
the context sequence (DEC-252) and can never become current (DEC-265).
`shown-cells` answers the cells on display, bottom to top: the current
context's, then the pinned context's, then the shown pad's. A pad is a
context outside the sequence too (`:pad` role, SL-030); a hidden pad is not
shown (DEC-281). Each shown cell is replanned every
pass, an empty one too.

The display is a list of **tiers**, bottom to top. A tier is a cell and one of
its plan layers, its tiles or its floats (DEC-270): the current context's
tiles, its floats, then the pinned context's floats, then the shown pad's
floats. A tier's plan is its
cell's plan restricted to its layer. The topmost tier that holds a window owns
it, and lower tiers' plans omit it (DEC-267). A maximised window hides only its
own tier; fullscreen covers every tier (DEC-271). Composition, chrome, the
raise order and hit-testing walk the tiers. `showing-cell` asks which shown
cell holds a window, top down, and reads no plan.

Ownership, focus and history stay per cell. A seat's keyboard is in its
**active cell**, the shown cell it last took the focus in (DEC-270).
`keyboard-focus` answers the focused window and the cell it is in; a command
that acts on the focus or the selection takes that cell (`focused-cell`), and
one that acts on the current context's layout takes `presented-cell`.

## Render sequence

On `render_start`, orrery uses the display: the tiers of each shown cell's
stored plan. It sends each tier's window operations in plan order, bottom to
top: show and position a visible window, or hide it. Then it hides every live
window no tier's plan places. It uses each window's last reported size to align
it relative to its planned rect.

Next it destroys chrome surfaces unmapped in the preceding render,
reconciles live chrome with the plan and applies the stacking order. An
unfocused tiled ring sits below the container borders, which sit below the
bars. The focused tiled ring sits above
bars and can cover the neighbouring bar. A visible float's ring is immediately
below its own client in the bottom-to-top float order. Each tier's stack is
raised in turn, bottom to top; only the tier that holds the primary seat's
focused window raises it as focused. Interaction outlines are raised once,
above every tier; the selection outline is drawn only by the tiles tier of the
focused cell. Rings are screen surfaces with empty input regions.
A folded strip with a target has an input region for the named-surface press.
This step uses the plan's style, current window sizes, labels and primary-seat
focus (DEC-041, DEC-234, DEC-242, DEC-249, ISS-032). orrery ends with `render_finish`.

## Source boundaries

ADR-003 and DEC-014 place orrery's code in six layers. Each layer has a
package and may depend on its own layer and lower layers (REQ-033).
`src/packages.lisp` declares the packages and `orrery.asd` loads them in order.

| Layer | Package | Owns |
|---|---|---|
| L0 | `orrery.foreign` | C bindings for libxkbcommon, cairo and shared memory |
| L1 | `orrery.model` | Pure decisions and data, including the tree, plan, keymaps and reconciliation. Also defines the mailbox and gate. |
| L2 | `orrery.wm` | Live WM state, manage and render steps, and protocol appliers |
| L3 | `orrery.river` | Methods that handle generated Wayland events and call L2 |
| L4 | `orrery.session` | Connection, session lifecycle, the mailbox API and the REPL keymap API |
| L5 | `orrery.commands` | Commands and the default keymaps |
| Facade | `orrery` | The public REPL names exported from the layers |

An L1 decision can return operations describing what to send. L2 gathers
the inputs and applies those operations to live protocol objects. For
example, `arrange-operations` returns size proposals, and
`render-operations` returns show, position, hide and raise requests.
`send-operation` translates each into a river request. Binding and chrome
reconciliation use the same division between deciding and applying. Some
steps, including window adoption, reaping and sending focus, still make
requests directly. ADR-003 calls for adopting the pattern a step at a time.

The generated event generic functions dispatch to the L3 methods. Keymaps
carry command symbols so lower layers can call a binding target without
depending on L5. L1 sends no protocol requests.

`just lint` checks package dependencies and qualified internal references.
POL-001 also fails lint when SBCL warns about an undefined reference.
An unqualified `defmethod` can silently create a different generic function
in the wrong package, which leaves the intended event unhandled. That case
needs review or a behaviour test. Tests under `t/` may use layer internals.

The vendored `cl-wayland-client` generates Lisp classes and request
functions from protocol XML. `asdf-generated-system` builds each protocol
as an ASDF dependency (DEC-001, DEC-002). Load the protocols through orrery.
Reloading a protocol system by itself replaces orrery's event methods
(DEC-015, ISS-003).

## Failure containment

| Where | Behaviour |
|---|---|
| Manage or render event handler | `unwind-protect` attempts the finishing request when control leaves the sequence body (REQ-029). |
| Mailbox dispatch via `run-contained` | A message that signals an `error` produces a warning. Later messages still run (REQ-030). |
| Cell evaluation | An `error` produces a warning and an empty plan. The manage sequence can proceed to send focus (REQ-030). |
| Wayland event dispatch | `skip-event` is available as a restart. Choosing it returns to dispatch. |
| Off-thread `call-in-wm` | A function's `error` is delivered to its caller. |
| Chrome operation | The chrome applier contains errors per operation. Some render and cleanup steps sit outside that boundary (IMP-040, RSK-006). |

The plan must refer only to live window proxies at each exit from
`manage` (REQ-031). Reaping clears it before destroying window proxies.
Replanning clears it before evaluation, so an exit that escapes the
evaluation leaves an empty plan. A failure in an ordinary manage step may
skip later steps. The finishing request still runs when the stack unwinds.

An unhandled failure can leave the WM thread in the debugger until a
developer chooses a restart. Without the debugger, orrery currently has no
production handler that chooses `skip-event`. A process started with the
SBCL debugger disabled is expected to exit on such an error (RSK-004).
Stack exhaustion in an unbounded rule can escape the evaluation handler
(RSK-003). Warnings go to the WM thread's error output. The on-screen
notice in PRD-001 REQ-021 is planned.

## Startup and shutdown

`start` connects to the selected Wayland display, discovers globals and
binds window management, xkb bindings, the compositor and shared memory.
It binds layer shell when river offers it. If binding fails, it releases
what it has bound and disconnects. On success it publishes `*wm*` and
starts the WM thread. `spawn` starts a shell command with the managed
display in `WAYLAND_DISPLAY`.

`main` starts through `start-restored`. It resolves the restart-state path and
the river session's identity (`restart-store`), starts the saver, reads the
file (`read-restart-state`), and starts the WM *held*, with what was read
and with the saver subscribed. `start` seeds the minter so no new id
collides with a saved one. After the init file loads, `release-restore-hold`
posts one mailbox item that clears the hold and applies the restore. A file
that is missing, unreadable, of another format or from another river session
is reported once and gives a fresh start; an unreadable one is set aside as
`.bad`. An interrupt during the read ends the start and leaves the file as
it was, unmarked. The saver is stopped after the WM thread ends.

### Shutdown

`stop` calls `end-session` through `call-in-wm`. `end-session` records the
request once. The normal shutdown takes two manage sequences (DEC-062).

1. After the mailbox batch, leave every mode, try to cancel outstanding key
   eating, and ask river for another manage sequence. The ordinary manage
   steps still run. river applies any cancellation sent at this sequence's
   `manage_finish`.
2. After the next mailbox batch, send river's `stop` and skip the ordinary
   steps. The event handler sends `manage_finish`. Sending the stop in a
   separate sequence lets the cancellation take effect before river makes
   its seat objects inert.

When river reports `finished`, or refuses window management with
`unavailable`, the dispatch loop ends. The WM thread closes the gate,
cleans up chrome, releases the globals and disconnects. The gate prevents
other threads from sending while the WM thread releases the connection.

When `main` unwinds, it stops the saver, which writes the newest snapshot
it holds; a publish after that is lost (DEC-203).

When called from another thread, `stop` also waits for the WM thread, up
to a separate join timeout. A stop called on the WM thread returns without
joining. On the join-timeout path, `stop` can clear `*wm*` while the old WM
thread is still active (RSK-009).

## Control interface

External programs reach the WM through a Unix socket (QUE-002, DEC-109,
DEC-119, DEC-121). It serves only the command table: no eval, and no text
run as code or passed to a shell.

- **Command table.** `defcommand` and `defquery` define a function and
  register it, with its typed parameters and its docstring. The table value
  and its functions are pure (L1); `*command-table*` in the session holds the
  current value. Each value is immutable: a definition replaces the global
  with one `setf`, and a request reads it once. `define-parameter-type` gives
  a type a pure parser (socket thread) and a resolver (WM thread, may refuse).
- **Wire.** A request is one JSON line of at most 64 kB: `cmd` (a command or
  query name), `args` (strings or integers), `lines` (picker lines for a
  query). The reply is one JSON line: `ok` (null for a command; items, or
  lines, for a query) with optional `warnings`, or `err` and `message`. Error
  names: `malformed`, `too-long`, `unknown-command`, `bad-arguments`,
  `refused`, `failed`, `no-answer`, `not-running`, `internal`. `ok` means the
  function ran on the WM thread and did not refuse; it does not acknowledge
  what river does later.
- **Queries.** `contexts` (`id`, `position`, `name`, `current`, `windows`),
  `windows` (`id`, `app_id`, `title`, `focused`, `contexts`, `attributes`),
  `commands` (`name`, `kind`, `parameters`, `doc`, the whole docstring, and
  `summary`, its first line), `tree` (`depth`, `kind` — `context`,
  `container` or `window` — `id`, the id the item stands for, and `text`, its
  own line, indentation included:
  `context` takes an optional designator and lists the context's own line,
  then an item a line of its tree, depth first, two spaces a level, ids as
  `@id` — the form a designator takes, so a printed id can be typed back —
  the focused window marked `*`, and every item whose weight is not 1 marked
  with it to two decimal places). `id` is the item's own id — the context's, a
  container's or a window's — so a caller that needs to act on an item reads
  it here rather than parsing `text`; the line is unchanged and carries no id
  field of its own.
  `attributes` is an object of caller-chosen keys to
  a string or an array of strings; a window with none carries `{}`, never
  `null`. Lines carry ids as `@id`; a designator argument accepts the same
  form.
- **Attribute writes.** `set-window-attributes` takes a window designator and
  one `attributes` argument: JSON text holding an object of key to a string or
  an array of strings. A key is 1–64 characters from `A-Za-z0-9._-/`; a value
  is a string of 1–256 characters or an array of 1–16 of them; `null` deletes
  the named key. A write merges — named keys keep their value, null-named keys
  are removed — and the record is kept sorted by key. One payload and one
  window's record each hold at most 32 keys and 8,192 UTF-8 bytes of compact
  JSON. A payload violation answers `bad-arguments` on the socket thread; a
  merge that would exceed the record's bound answers `refused` on the WM
  thread and changes nothing. An id naming no window is `refused`. No command
  clears a whole record.
- **Server.** `main` starts it after `start` and stops it after the WM thread
  ends; a start that fails is reported and the session runs without a
  socket. Path `$ORRERY_SOCKET`, else
  `$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.sock`; parent owned by the user,
  mode 0700; socket mode 0600. orrery never removes a file it finds at the
  path. One thread serves one connection at a time: read (1 s deadline),
  parse and validate, `call-in-wm`, write (1 s deadline), close. Stop ends
  admission, unlinks the path if it is still the file this server bound, and
  joins the thread for the larger of 2 s and the two deadlines together.
- **Client.** `bin/orrery`, a generic shell client over `jq` and `socat`
  (DEC-119): exit 0 ok, 1 err, 2 no socket or no reply.

## Verification

| Contract | Where to check |
|---|---|
| Mailbox order, error containment and gate synchronization | `t/mailbox.lisp`, `t/gate.lisp` |
| Thread guards, plan publication and the plan before proxy destruction | `t/cell.lisp` |
| Call abandonment, calls pending at shutdown, `refresh` racing `stop`, and a call that leaves without returning (`call-unwound`) | `t/shutdown.lisp` |
| Command table, request parsing, outcomes and replies | `t/control.lisp` |
| Socket lifecycle, deadlines, existing paths, the client | `t/control-headless.lisp` |
| Size proposals at clients and recovery when the harness chooses `skip-event` | `t/arrangement.lisp` |
| Stop from an eating mode, including injected failures in cancellation and reconciliation | `t/modes-headless.lisp` |
| Chrome request order, cleanup and faults against a real headless river | `t/chrome-headless.lisp` |
| Package and source dependencies, and the facade | `t/layers.lisp`, `just lint` |

The headless tests use one seat. Running with the debugger disabled and the
50 ms p95 target for key-bound focus and context switching (PRD-001 REQ-023)
still need evidence.

## Decisions

SPEC-001 is the container-level spec. It descends directly from PRD-001 by
the user's decision on 2026-12-04. SPEC-002 is its child, and the planned
input spec belongs at the same level as SPEC-002 (IMP-034).

The WM process owns cell storage and the lifetime of the plan's window
proxies. The arrangement engine owns the plan value and its computation.
The order of the current manage steps is design prose. A later slice can
change the order if it preserves the requirements.

## Concerns

- **Thread ownership (REQ-027).** The shared objects are named: the mailbox,
  the gate, reply coordination, the restart-state handoff (immutable values
  only) and the saver's set-aside mark (REV-023). Startup and shutdown
  lifecycle state is still outside that list. ADR-004 also
  allows off-thread reads of immutable tree and plan values, while REQ-027
  reserves all WM state reads to the WM thread. The distinction is between
  obtaining a current value from a live cell and reading a value the caller
  already holds.
- **Synchronous calls (REQ-028).** The manage-sequence guarantee describes
  off-thread calls. The same-thread criterion permits an immediate call in
  the current protocol context. The timeout covers waiting to start. The
  started caller waits for a reply. A non-local exit settles the call as
  `call-unwound` (SL-011).
- **Sequence completion (REQ-029).** Cleanup attempts the finishing request
  when control unwinds. Progress after a failure also depends on resuming
  dispatch and retaining a working connection. PRD-001 REQ-021 still needs
  a production recovery path for unhandled errors (RSK-004).
- **Shutdown (REQ-032).** Its acceptance criteria still describe the older
  one-sequence stop. DEC-062 requires two. Both answer with
  `manage_finish`. The scope of the no-send rule must distinguish ordinary
  manage steps, finishing and teardown requests, and off-thread sends.

## Open design questions

- **QUE-001 (PRD-001 OQ-7).** How does a developer attach to orrery when it
  runs as the session WM, and how does the session recover if dispatch
  pauses or the process exits?
- **QUE-002 (PRD-001 OQ-6).** Which external control interface should orrery
  expose? Answered 2026-12-06; see [Control interface](#control-interface).
