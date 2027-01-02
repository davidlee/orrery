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
how the arrangement engine derives a plan from a layout tree. SPEC-003 describes
contexts, the display stack and the focus rules that depend on it.
SPEC-004 describes the restart state: what is saved, the file, the restore
and the saver. SPEC-006
describes input: seats, focus and key bindings. The product goals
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
starts, so an item that fails loses only itself and is reported. An item
that is a unit (ADR-006) also has the WM's owned state restored; any other
item keeps what it did. When an item's run leaves
abnormally with items still queued, the drain requests another sequence,
unless the sequence started `:stopped`. The *gate* protects sends
from other threads against connection teardown. Closing it waits for a sender
already inside and excludes later senders. A third object, the *wakes*,
coordinates with orrery's own wake service and not with callers
([The wake service](#the-wake-service)).

- `refresh` sends `manage_dirty` and flushes the connection through the gate.
  river schedules a manage sequence so orrery can lay out the windows again.
  `refresh` returns after the send.
- An off-thread `call-in-wm` posts a message and requests a manage sequence.
  The function runs as a unit (ADR-006). It returns the function's values,
  or signals again in the caller any serious condition the function
  signalled. The caller is released after the unit's commit actions ran; an
  action that fails is logged, not part of the outcome. Each message has a claim shared by the caller and the WM thread.
  If the caller claims it first on timeout, it abandons the function and
  receives `no-answer`. A pending call that sees the gate close
  receives `not-running`. Once the WM thread claims the message, the caller
  waits for its outcome (REQ-028). A function that leaves without returning
  or signalling, for example through `skip-event`, settles the call as
  `call-unwound` in the caller.
- A `call-in-wm` made on the WM thread calls the function directly; inside
  a unit it joins that unit. Code that
  needs a manage sequence must already be in one on this path.

Some facade readers, including `wm-windows`, have no thread guard. Use them
through `call-in-wm`. The mailbox and gate coordinate
ordinary handoffs. Startup, shutdown and synchronous replies also involve
shared lifecycle or per-call state. See [Concerns](#concerns) for the scope
of the ownership rule.

## Manage sequence

The `manage_start` event opens a sequence. orrery runs these steps in the
normal path, then sends `manage_finish`. See [Shutdown](#shutdown) for the
stop path.

0. Settle the restore (`settle-restore`): when the WM holds a saved state,
   the hold is released and no stop was requested, build it and install it
   (SPEC-004 § The restore). Then settle the displays (`settle-monitors`; SPEC-003
   § Displays come and go), so that every command sees them as they are: match new
   outputs to monitors, take windows back, move the windows of those that went,
   and put the keyboard on the focused output. `release-restore` does it too. It
   is one unit: a failure is rolled back and tried once more, in one further
   sequence.
1. Drain the mailbox. REPL changes and key-bound commands can affect
   later steps in this sequence.
2. Reap closed windows, then adopt new ones, unless the WM is held for a
   restore. An adoption right after a restore is quiet: it places the windows
   that opened while no orrery ran without taking the focus. Clear their chrome, every cell's
   stale plan and their tree entries before destroying the window and node proxies.
   Drop the closed windows from each seat's focus history. Place or keep each
   window that waits for an activation token, then place each new window a
   window claim accepts in the claim's context: as a float when the claim has a
   box, and otherwise as any new window is. A window that a claim may still take
   by token waits, hidden and in no context (SPEC-003 § Window claims). Insert
   the other new windows into the current context's cell on the focused output
   (SPEC-003 § Where a window lands) and give each the
   primary seat's focus as it arrives. Mark each new window tiled and ask it to omit client decorations.
3. Reconcile key bindings, xkb seats and layer-shell seats, then reap removed
   seats. Dependent binding objects are released before their seat proxy.
4. Classify the windows (`derive-classifications`): call every enabled classifier
   on every adopted open window, and replace the WM's copy of the result
   (SPEC-005 § Classifiers, DEC-498). Everything that can change a fact a
   classifier reads comes before it, so this sequence's plans carry this
   sequence's classifications. Then build and store a plan for each shown cell, then propose sizes from each
   tier of the display at rest (`target-tiers`). So a client is never resized to a
   size that a fold only passes through.
5. Send focus changes. The final step uses the focus after commands, window
   closures and adoption. It suppresses repeat requests for the same focus,
   allowing a layer surface to keep the keyboard while orrery's focus is
   unchanged (IMP-039).

Every sequence, however it ends and in every stop phase, runs two steps in
the cleanup of an `unwind-protect` around the whole sequence. First
`settle-keyboards` works out which window river gives each seat's keyboard
when the sequence finishes (SPEC-006 § Which window has the keyboard). Then
`publish-state` builds an immutable snapshot and, when it differs from the last
one published, hands each state subscriber `(old new)`. Nothing is published
while a restore is unsettled. Neither step signals. `publish-state` and the
subscriber functions are defined in `src/wm/restore.lisp`; SPEC-004 states
what the snapshot holds and when two are equal.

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

Each context has one cell for each monitor, always (ADR-005, DEC-524).
`presented-cell` answers the one a monitor shows, by default the focused
monitor's, which is the current context's. A cell holds the layout tree, the
stored plan, the
insertion hint for the next new window and its minter. `edit-tree` is the
single path for replacing the tree. `make-cell` and `edit-tree`, the only
writers of the tree, stamp ids on containers that lack one (SPEC-002).
`announce-window` gives each new window an id from the same minter
(DEC-092). The cell replaces its stored plan on replanning and
clears it when removing closed windows.

Both the stored plan and a command's fresh plan use `plan-inputs`. It
supplies the area of the cell's own output, the primary seat's effective focus
history and the style of the cell's context (SPEC-003 § Contexts). A command evaluates a fresh plan on demand
to see earlier edits in the same mailbox batch. That evaluation leaves the
stored plan and river untouched (DEC-032).

River announces an output before it says which display it is. Until `wl_output`
has sent its name and description, and the output has a size, it is not laid out.
A window whose output may be that one is told no size.

### Shown cells and tiers

Each connected output shows a stack of cells: that of the context it shows, the
pinned context's and its shown pad's. The stacks are joined with the output used
last on top, which decides who owns a window that two of them hold (DEC-522). Each
shown cell is replanned every pass, an
empty one too. The display is a list of **tiers**, bottom to top, and the
topmost tier that holds a window owns it. Composition, chrome, the raise
order and hit-testing walk the tiers. SPEC-003 states the stack, tiers,
ownership, the cell each command acts in, and the active cell.

## Render sequence

On `render_start`, orrery first advances what moves (`advance-motion`), at one
reading of a monotonic clock: the accordions that fold (`advance-folds`), then the
strips that slide (`advance-strips`). For each strip it works out the *offset*: how many
pixels right of its place in the stored plan it is drawn. When a strip's camera
has changed since the last render, a slide starts from where the held window was
drawn (DEC-337), and the offset eases to 0. Render alone starts, advances and
ends slides (DEC-338). The stored plan and the cell's camera know nothing of
them. A strip is drawn at rest when:

- the last render did not draw it as a strip, or a tile in it is zoomed
  (DEC-340);
- a tier of the same output shows a fullscreen window;
- a tile drag has run since the last render (DEC-339);
- the wakes are closed, so nothing is left to finish a slide.

**Folds.** When another child of an accordion opens, the edges between its children
ease from where they were drawn to their new places (`fold-after`,
`src/model/animation.lisp`; DEC-486). `advance-folds` evaluates the cell again with the
children placed at those edges, so each client's clip and its bar come from one plan.
The clip is the mask: no client changes size. An accordion is drawn at rest when:

- its own rect has moved or changed size, as in a resize drag, since its neighbours are
  drawn at their targets (DEC-488);
- it gained or lost a child, or one of its children is a container;
- the last render did not draw it;
- the wakes are closed.

A cell is evaluated again only when its target plan has changed or a fold in it moves.
A failed evaluation draws the cell at rest on its stored plan.

Render then says whether anything still moves: the wakes tick while a strip is drawn
off its rest or an accordion folds, and not otherwise ([The wake service](#the-wake-service)).

Then orrery uses the display: the tiers of each shown cell's frame plan, which is
the stored plan, folded and shifted as the motions stand (SPEC-003 § Tiers). It sends each tier's window operations in plan order, bottom to
top: show and position a visible window, or hide it. Then it hides every live
window no tier's plan places. It uses each window's last reported size to align
it relative to its planned rect.

**The cut** (DEC-527). While river has a second output, each window and its shadow
are cut at the edge of their output by river (`set_clip_box`), and other chrome by
orrery (SPEC-010 § Cut at the output's edge). A window wholly outside is hidden.
The plan does not change, so focus still reaches such a window. With one output
nothing is cut and nothing about it is sent. This needs `river_window_manager_v1`
version 3.

Next it destroys chrome surfaces unmapped in the preceding render,
reconciles live chrome with the plan and applies the stacking order. An
unfocused tiled ring sits below the container borders, which sit below the
bars. The focused tiled ring sits above
bars and can cover the neighbouring bar. A visible float's ring and title are
immediately below its own client in the bottom-to-top float order. Each tier's stack is
raised in turn, bottom to top; only the tier that holds the primary seat's
focused window raises it as focused. Interaction outlines are raised once,
above every tier; the selection outline is drawn only by the tier that holds that
window, tiles or floats. This step uses the plan's style, current window sizes, labels
and primary-seat focus. SPEC-010 states how chrome is derived, drawn and pressed.
orrery ends with `render_finish`.

## The wake service

Orrery wakes itself for what no event of river's will bring. One session thread does
it, the *wake service* (`src/session/wake-service.lisp`; DEC-453). It waits on the
*wakes* (`src/model/wakes.lisp`): a list of deadlines, and whether to tick. When one is
due it sends `manage_dirty` through the gate. It decides nothing: the WM thread works
out, from the clock, what each sequence is for.

- **Ticks.** While something moves, one every 1/60 s, so river opens a manage and then a
  render sequence for each frame. After the motion ends, at most two late sequences
  follow (DEC-341). The WM thread alone turns ticking on and off.
- **Deadlines.** `wake-at` sets one, from any thread. A window that waits for a claim
  (SPEC-003 § Window claims) and orrery's own message (SPEC-010 § Orrery's own message)
  use it. It is never cancelled, since a sequence with nothing to do is harmless. One
  sequence serves every deadline that has passed.
- **Calls.** `call-at`, on the WM thread, has a function called in the first manage
  sequence at or after a deadline: `manage` posts what is due before it drains the
  mailbox. It cannot be cancelled either, so the function decides for itself whether it
  still applies.
- **The end.** The service closes the wakes as it ends, however it ends, and asks for
  one last sequence. From then on nothing slides, folds or waits: `wake-at` answers NIL,
  and `call-at` posts its function at once.

## What the user is told, and the lock

**Reports.** `report-to-user` (`src/session/reports.lisp`) says one line on stderr and on
screen, from any thread. On screen it is a notification from noctalia. When noctalia is
missing, fails or does not answer within 1 s, it is orrery's own message (SPEC-010
§ Orrery's own message). It waits for nothing and signals nothing. A unit that fails
after it does not take it back (ADR-006).

**The context's name.** With `*show-context-name*` set (it is `nil` by default), each
change of the current context shows the context's name, or its position when it
has none. So does a focus that goes to an output held on another context. When a
hold begins or ends, by a key or by a jump, the message is "NAME held" or "NAME
released". It is shown
in noctalia's on-screen display, or as orrery's own message under the same
conditions as
a report. `start` adds the state subscriber that does it (`context-name-subscriber`), so
every route to a context is covered, and a first state or an undone command shows nothing.

**The lock.** Orrery asks another program to lock the session, and only river's
`session_locked` says that it is locked. A locker's own success proves nothing. One
attempt at most is pending, and it has up to two phases of 2 s each (DEC-514):

1. noctalia is asked to lock. The phase ends when noctalia fails or its time is up.
2. swaylock is started, once. When its time is up the user is told "Lock unconfirmed".

Without noctalia the attempt begins with the second phase. When swaylock is due and
missing, the user is told at once that the screen is still unlocked. Both messages are
orrery's own, since noctalia has just failed.

`lock-attempt-after` (`src/model/lock.lisp`) decides each step as a pure function of the
attempt and an event. The WM thread applies it: at the press, at `session_locked`, at the
phase's deadline (`call-at`, § The wake service) and when a thread that watches noctalia
posts its failure. A lock ends the attempt as the event arrives. Each phase is an object
of its own, so a late timer or reply for an earlier one changes nothing. An attempt is
not undone by a unit that fails after the press (ADR-006).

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
| Facade | `orrery` | The public REPL names exported from the layers; its contract is SPEC-005 |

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
| A unit (ADR-006): a command, press, posted item, cross-thread call, claim callback, drop or workspace activation | CALL-UNIT. A unit that does not return normally leaves the WM's owned state as it was before it and sends nothing it deferred. Its failure is reported once, after the restore. A restore that fails ends the WM thread without publishing. |
| Mailbox dispatch | Each message runs in CALL-CONTAINED, the one containment primitive. A message that signals any serious condition is reported once through the error log. Later messages and the rest of the sequence still run (REQ-030). |
| Arrange and advance-folds | Each shown cell is contained. A failed evaluation is reported; arrange stores the empty plan and keeps the camera, and advance-folds draws the cell at rest on its stored plan. Send focus still runs (REQ-030). |
| A classifier's pass | One contained step for each classifier. A failure, entering the debugger included, is reported once and disables that classifier until it is defined again; its answers in that pass are dropped. The other classifiers and the rest of the sequence still run (DEC-493). |
| Wayland event dispatch | `skip-event` is available as a restart. Choosing it returns to dispatch. Under `main`, the session debugger hook chooses it. |
| Off-thread `call-in-wm` | Any serious condition the function signals is delivered to its caller, after the unit's commit actions (REQ-028). |
| The wake service | A condition is reported and ends the thread, which closes the wakes and asks for one last manage sequence, so a strip in mid-slide goes to rest, a waiting window is placed and every timed call runs. From then on strips jump. A river that stalls for about 5 s in mid-slide can cause this (ISS-049). |
| Chrome | Each chrome operation, each raise and each surface's destroy is contained. A surface that fails to destroy keeps what it has not released and stays listed for the next render (RSK-006: create and draw cleanup stays open). |

Every containment point reports through one sink, which the session sets:
each failure is one `*error-log*` entry with its kind.

The plan must refer only to live window proxies at each exit from
`manage` (REQ-031). Reaping clears it before destroying window proxies.
Replanning clears it before evaluation, so an exit that escapes the
evaluation leaves an empty plan. A failure in an ordinary manage step may
skip later steps. The finishing request still runs when the stack unwinds.

Under `main` (`*skip-wm-errors*`), the WM thread binds a session debugger
hook (`src/session/skipping.lisp`, IMP-005), because a WM thread waiting in
the debugger stalls river and every client. An error with `skip-event` in
reach is recorded in `*error-log*` (read with `recent-errors`), reported,
and the event is skipped. Any other error ends the WM thread, and with it
`main`, so river's init can start a fresh orrery; the restart state brings
the arrangement back (SPEC-004). Other threads, and a WM started at the
REPL, get the debugger, where a developer chooses a restart.
Warnings go to the WM thread's error output. The on-screen
notice in PRD-001 REQ-021 is planned.

## Startup and shutdown

`start` connects to the selected Wayland display, discovers globals and
binds window management, xkb bindings, the compositor and shared memory.
It binds layer shell when river offers it, and `river_activation_manager_v1`,
an extension of the user's river fork, likewise (DEC-452). If binding fails, it releases
what it has bound and disconnects. On success it publishes `*wm*`, starts the
wake service and then the WM thread. A wake service that cannot be made is reported,
and the session goes on with strips that jump. When the WM thread cannot be made, `start`
tears the WM down before it signals the error, so it can be called again. `spawn` starts a client with
the managed display in `WAYLAND_DISPLAY`. It takes a shell command as a
string, or a program and its arguments as a list or vector of strings, passed on
word for word with no shell. `:directory` gives the client a working directory;
the WM's own never changes. Before it launches or claims anything, `spawn`
signals for a malformed command, a directory that cannot be entered and, for a
list or vector, a program that is not found or not executable. It does not check
a shell command (`src/session/programs.lisp`).

A client is given the user's environment, not orrery's. A launcher that changes a
variable for orrery's own use first saves it in a private pair, `ORRERY_HAD_NAME` and
`ORRERY_OLD_NAME`, and `spawn` gives the client the saved value, or no variable where
there was none. A pair already there is left alone, so the first launcher to save keeps
the user's value. The pairs never reach a client. The header of
`src/session/client-environment.lisp` defines the format.

With `:attributes`, `:match`, `:app-id` or `:lifetime`, `spawn` also claims the
window its command opens, for the context current at the call, in one call on the
WM thread (DEC-455; SPEC-003 § Window claims). It writes `:attributes` to that
window before placing it. It recognises the window by `:match`, or without one by
its process descending from the launched one (DEC-457), and failing either by the
activation token it gives the command in `XDG_ACTIVATION_TOKEN` (DEC-451).
Without the activation extension there is no token, and no window waits.
Recognition is best effort: a window not recognised in time is placed as usual,
untagged. When the command that called `spawn` fails, its rollback drops the
claim and the process runs on (ADR-006).

A session starts in `run-session` (`src/session/main.lisp`), however orrery was loaded:
from a checkout by `scripts/session.lisp`, or from the saved executable. It removes a
stale control socket (§ Control interface) and calls `main`. A REPL calls `start`, which
removes nothing.

`main` starts through `start-restored`. It
resolves the restart store (`restart-store`), starts the saver, reads the
file, and starts the WM *held*, with what was read and with the saver
subscribed. It starts the control socket, loads the init file,
requests the first load of the project registry (§ The project host), then
releases the hold (`release-restore-hold`). Nothing waits for that load. The
saver is stopped after the WM thread ends, before the control socket. SPEC-004 states the store, the
read and its degraded cases, the hold and the restore.

The WM thread's first act is `wl_display.sync`. When river answers it,
`main`'s `:on-ready` prints and flushes "orrery: managing <display>", only if
the WM is not finished, not stopping and has the layer shell bound (DEC-432).
The line therefore means river has processed this instance's binds; a refused
bind prints none. A REPL start passes no `:on-ready` and makes no sync.

Once the hold is released, `main` posts a function that prints and flushes "orrery:
startup-complete", unless the WM has stopped or is stopping. An init file that fails
still counts as loaded; one that stops orrery prints no such line. Whoever runs the
session reads both lines from orrery's stderr; SPEC-011 § What counts as a failure says
what the installed session's supervisor makes of them and of the exit status. Each is
one write to the descriptor, starting and ending with a newline, so no other thread's
output can garble it.

### The project host

The project host (`src/session/projects.lisp`) loads the registry of SPEC-008
for one WM. A declaration file is any Lisp, so each load runs on a thread of its
own, and may take for ever without holding up the WM thread, startup or the end
of the process. What acts on the whole process is not confined: a call of
`sb-ext:exit`, an exhausted heap, a global value the file sets.

- **Ticket.** The newest load alone may publish. A request replaces a load that
  is still preparing. It is refused while a load is being published, and while
  two are unfinished; two files that both hang need a restart of orrery.
- **Gate.** A load commits inside the host's gate, after checking there that it
  is still the newest and that the host has not retired. The WM thread never
  takes the gate. It takes only a short lock on the ticket and the counts.
- **Outcome.** The load gives back its place, then posts its status to the
  mailbox. A failure keeps the published projects, and is told to the user, not
  entered in `*error-log*`. A missing file at startup is no failure.
  The load at startup is told on screen only when it fails, else on stderr alone.
- **Retirement.** A retired host admits no commit. One already admitted finishes
  once, on its own thread.

A request takes effect at once: a unit that fails after it does not take it back
(ADR-006).

### Shutdown

`stop` calls `end-session` through `call-in-wm`. `end-session` records the
request once. The normal shutdown takes two manage sequences (DEC-062). The
`quit` command posts `end-session` to the mailbox and asks for a sequence
(IMP-215), so a key press, which runs after its sequence has read the request,
still reaches the stop. Under a session script that loops, the exit that
follows is a restart.

1. In the sequence after `end-session`, leave every mode and try to cancel
   outstanding key eating, then ask river for another manage sequence, and
   only then mark the stop `:leaving`. A sequence that starts with the stop
   requested does this first; one in which a mailbox message requested it
   does it after the batch. The ordinary manage steps still run. river
   applies any cancellation sent at this sequence's `manage_finish`.
2. The next sequence sends river's `stop` first and does nothing else: no
   drag clearing, no restore, no mailbox batch, no ordinary step. Messages
   still queued are dropped; their callers get `not-running` when the gate
   closes. The event handler sends `manage_finish`. Sending the stop in a
   separate sequence lets the cancellation take effect before river makes
   its seat objects inert.

A sequence that ends with the stop still requested (an unwind kept step 1
from asking) asks river for one more, once per stop (DEC-424, DEC-431).

When river reports `finished`, or refuses window management with
`unavailable`, the dispatch loop ends. The WM thread closes the gate and the
wakes, which ends the wake service, and retires the project host without
waiting for it. It then cleans up chrome, releases the
globals and disconnects. The gate prevents
other threads from sending while the WM thread releases the connection.

`main` alone ends the process, through `request-process-exit`. On `main`'s
thread it exits; from any other thread it interrupts `main`'s thread to exit,
so the exit unwinds `main` and runs its cleanup before other threads are
ended. The first caller takes the one shutdown claim; a request after it does
nothing (DEC-430). SIGTERM's handler, which `main` installs, ignores further
SIGTERMs and requests the exit (DEC-425). The exit code is 0 when river
finished with the WM, else 1, so the init loop starts a fresh orrery.

`main`'s cleanup begins by taking the claim and ignoring SIGTERM; the step
into it cannot be interrupted. It then stops the saver, which writes the
newest snapshot it holds; a publish after that is lost (DEC-203, SPEC-004
§ Saving). It stops the control socket, which ends each event stream
(§ Control interface). Last, it waits at most 5 s for a commit the project host
has admitted (`close-project-host`), and says on stderr when that runs out. Every wait in the cleanup is bounded, except a saver
write that hangs in the kernel (DEC-425).

Called from another thread, `stop` waits for the WM thread `:timeout`
seconds in all (default 5): the call to `end-session` takes what it needs and
the join the rest (DEC-423). When the thread ends in time, `stop` waits for an
admitted project commit with what is still left. When river ends a REPL session
and no `stop` is waiting, nobody waits for that commit. `stop` answers NIL when nothing was running and
`:stopped` when the thread ended in time. When the deadline passes under
`main`, it calls `*stranded-stop-hook*` (`request-process-exit`) and answers
`:exiting`: the process exits through `main`'s cleanup, which skips step 1,
so river may eat one key across the restart (DEC-430). Elsewhere it writes
one log line and signals `still-running`. `stop` never clears `*wm*`; only
tear-down does. A stop called on the WM thread returns without joining and
asks for no sequence, so from a key press the stop waits for the next one;
`quit` does not. Neither escalates when river withholds sequences (DEC-431,
ISS-072).

## Control interface

External programs reach the WM through a Unix socket (QUE-002, DEC-109,
DEC-119, DEC-121, DEC-303). It serves the command table and a stream of
events: no eval, and no text run as code or passed to a shell.

- **Command table.** `defcommand` and `defquery` define a function and
  register it, with its typed parameters and its docstring. The table value
  and its functions are pure (L1); `*command-table*` in the session holds the
  current value. Each value is immutable: a definition replaces the global
  with one `setf`, and a request reads it once. `define-parameter-type` gives
  a type a pure parser (socket thread) and a resolver (WM thread, may refuse).
- **Wire.** A request is one JSON line of at most 64 kB: `cmd` (a command or
  query name), `args` (strings or integers), `lines` (picker lines for a
  query), `actor` (who is asking: `user`, `agent`, `application` or `system`;
  `user` when absent; declared, not authenticated: IMP-247). The reply is one JSON line: `ok` (null for a command; items, or
  lines, for a query) with optional `warnings`, or `err` and `message`. Error
  names: `malformed`, `too-long`, `unknown-command`, `bad-arguments`,
  `refused`, `failed`, `no-answer`, `not-running`, `internal`. `ok` means the
  function ran on the WM thread and did not refuse; it does not acknowledge
  what river does later.
- **Queries.** `tiers` (`tier`, `shown`), an item for each of `floats`,
  `pinned` and `pad` of the focused output, bottom to top (SPEC-003 § Hidden
  tiers), whose line is
  those two fields and carries no `@id`,
  `contexts` (`id`, `position`, `recency`, `name`, `current`, `windows`,
  `embeds`, `attributes`;
  `windows` and `embeds` join all the context's cells; `recency` is the 1-based
  rank by use, 1 for the current context and, on a held output, 2 for the shared
  one, never-visited
  contexts after the visited ones in the order they were made, DEC-373), which
  takes an optional context designator: without one it lists the sequence in
  order; with one it gives the one context it names, of any role (a pinned
  context or a pad by `@id`, a pad also by its name), whose `position` and
  `recency` are null and `current` false for an overlay; a designator naming no
  context is refused (DEC-416). The line stays `name position id`,
  `outputs`, an item for each connected output by position, left to right and then
  top to bottom (`name`, its connector, `description`, `x`, `y`, `width`,
  `height`, `context`, the id of the one it shows, `held`, `focused`, `pad`, the
  id of the one it shows, or null), `windows` and `orphans` (`id`, `app_id`,
  `title`, `identifier`, the
  foreign-toplevel identifier, `pid`, the process id of the window's client,
  null when river gave none, `width` and `height`, the size the client last
  reported, 0 until it reports one, `focused`, `output`, the connector of the
  output that shows it, or null, `contexts`, `minimised`,
  `attributes`, `classifications`, an object of classifier name to value, and
  `classification_sources`, of classifier name to source, each `{}` when there
  are none). The two maps are those of the last manage sequence that classified
  the windows, which are the ones painted: a query run in the same drain as an
  attribute write, behind it, sees the new attribute and the old classification
  (DEC-498). River calls the pid unreliable: a pid can be reused, and
  several windows can share one,
  `keymap` (`heading`, `keys`, `command`, `arguments`, `doc`, `summary`), which
  takes an optional keymap name, the root keymap by default, and gives an item for
  each target under each heading (SPEC-006 § Keymaps), `command` null for a
  function, and no cancel keys,
  `commands` (`name`, `kind`, `parameters`, `doc`, the whole docstring, and
  `summary`, its first line), `tree` (`depth`, `kind` — `context`,
  `container` or `window` — `id`, the id the item stands for, and `text`, its
  own line, indentation included:
  `context` takes an optional designator, and after it an output, the focused one
  by default, and lists the context's own line, which names the output when
  several are connected, as an embed's does,
  then an item a line of its tree, depth first, two spaces a level, ids as
  `@id` — the form a designator takes, so a printed id can be typed back —
  the focused window marked `*`, every item whose weight is not 1 marked
  with it, and then every item with a width of its own marked with that, as in
  `×2  width 0.33`, both to two decimal places. The root of the tree has
  neither mark). `id` is the item's own id — the context's, a
  container's or a window's — so a caller that needs to act on an item reads
  it here rather than parsing `text`; the line is unchanged and carries no id
  field of its own. Each item also carries `rule` and `params` (a container's;
  null otherwise, and `params` null when the rule has none), `app_id` and
  `title` (a window's), `weight` (null for the root and the context line),
  `width` (its own width, else null), `focused` and `minimised` (the item's own
  state, not an ancestor's), so no client parses the line (DEC-369).
  `plan` takes an optional designator of a context of the sequence (a pad or the
  pinned context is refused), and after it an output, the focused one by default,
  a name that is not connected being refused, and serves the display plan of that
  one cell, the plan
  `arrange` would show now, zoom included (`display-plan`, DEC-365): an
  `output` item (that output's rect, no id), an `area` item, each
  visible container with the ids of its visible windows, and each visible
  window with its `tier`, `tile` or `float`, in plan order; fields `kind`,
  `id`, `x`, `y`, `width`, `height`, `tier`, `windows`; line `kind x y width
  height tier id`. It serves nothing when no output is connected, or, with a
  warning, when evaluation fails. Floats are served whatever the floats tier
  shows.
  `classifiers` (`name`, `summary`, `doc`, `enabled`, `failure`, the report of
  what disabled it, else null, `worst_ms`, its longest pass, and `overruns`, its
  passes over the budget), an item for each registered classifier (DEC-500).
  `run` (`started`, `restored`, `config_loaded`), one item for this run of
  orrery: when it started, whether it restored a saved state, and when the init
  file last loaded completely, null until it has; times in milliseconds since
  the Unix epoch.
  `skipped-errors` (`time`, `kind`, `condition`), the failures the error log
  still holds (its newest 32), oldest first: when each was logged, as a
  universal time; its kind (`skipped` by the debugger hook, `contained` by a
  containment point, `effect` for a failed commit action, `restore-failed`
  for a rollback that failed); and its report, rendered when it was logged,
  not at query time (REV-054, IMP-179, REV-056).
  Encodings: a `:number` field is always a double, nil null; a `:params`
  field is an object of snake_case keys in plist order, each value by its own
  type (integer, other real as a double, string, `t` true, symbol its wire
  name, list an array), nil as `[]`, distinct from an absent key; a `:symbol`
  field is null for nil.
  `attributes` is an object of caller-chosen keys to
  a string or an array of strings; a window or context with none carries `{}`,
  never `null`. Lines carry ids as `@id`; a designator argument accepts the same
  form. A window designator may also be `KEY=VALUE`, the one window that has
  that attribute with that value, or that value in its list. When none or several
  do, it is refused (DEC-456). It may also be `process=PID`, PID a positive
  integer in ASCII digits: the window whose client is that process, or else
  the nearest ancestor of it that is some window's client
  (`windows-of-process`; `process-ancestry`, `src/model/process.lisp`). So a
  program in a terminal names the terminal it runs in, and a terminal started
  from another terminal's shell names itself. When the process is in no
  window, or its client has several, it is refused, as for an attribute. This
  form is read before `KEY=VALUE`: `process=42` never names an attribute
  called `process`, and `process=` with any other value is an attribute
  designator. Each resolution follows one process's parents through `/proc`
  on the WM thread, for at most 64 steps. Orrery keeps no table of processes
  and reads no process's arguments (DEC-496).
- **Attribute writes.** `set-window-attributes` takes a window designator and
  `set-context-attributes` a context designator (any role); each takes
  one `attributes` argument: JSON text holding an object of key to a string or
  an array of strings. A key is 1–64 characters from `A-Za-z0-9._-/`; a value
  is a string of 1–256 Unicode scalar values or an array of 1–16 of them; `null` deletes
  the named key. A write merges — named keys keep their value, null-named keys
  are removed — and the record is kept sorted by key. One payload and one
  window's record each hold at most 32 keys and 8,192 UTF-8 bytes of compact
  JSON (the "window's record" bound holds for a context's record too). A payload
  violation answers `bad-arguments` on the socket thread; a
  merge that would exceed the record's bound answers `refused` on the WM
  thread and changes nothing. A designator naming no window or context is
  `refused`. No command clears a whole record. A write that leaves a record
  equal changes nothing and emits no event. From Lisp, `set-context-attributes`
  also takes a native alist (NIL deletes a key) and validates it with the pure
  `checked-merge-attributes` before any write (DEC-417); `set-window-attributes`
  still takes only the parsed payload, until IMP-221.
- **Event stream.** `subscribe` is a reserved wire name: no command or query
  may take it. Its request may name the `events` it wants. An accepted one has
  no `ok` reply: the first line is a `snapshot`, then comes a line for each
  event, and `stopping` is last when the server stops and the client keeps up.
  It adds two error names, `unknown-event` and `too-many-subscribers`. The
  events, their fields and types are one table, `*event-table*`
  (`src/model/events.lisp`), and `change-events` works them out from an old and
  a new snapshot. `docs/control-socket.md` documents them. The vocabulary is
  provisional: events and fields may be added at any time (DEC-304). An
  event's window carries the `windows` query's fields, `identifier`, `pid`,
  `width` and `height` included; the size is the one at the last event, since
  a resize alone sends no event, and neither does a change of pid.
  `window_changed` reports a window whose app id, attributes, classifications or
  classification sources differ, that went from one output to another (not one
  that only comes into sight or goes out of it), or that lost a mark it had only
  in the layout of an output that was unplugged. `outputs` is the whole list of
  the query again, whenever any of it differs, right after `context_opened`;
  `snapshot` has it too. `layout_changed`, `window_minimised`, `window_restored`
  and `window_zoomed` name their `output` and are sent for each cell. An event's
  context carries `id`, `name`, `position`,
  `role` and `attributes`. `context_changed` reports a context present in both
  snapshots whose attributes differ; it follows `context_renamed` and precedes
  `contexts_reordered`. A context that opens or closes gets only
  `context_opened` (new facts) or `context_closed` (its last facts) (DEC-415).
  The `keymap` event tells the primary seat's active keymap
  when a mode is entered or left; the saved state does not keep it.
- **Subscribers.** Each has a thread and a bounded change queue (1024 changes),
  and there are at most 16. The WM thread only adds `(instant old new)` to each
  queue. A client that takes over 1 s to accept a line, or whose queue fills, is
  dropped, and it reconnects to get a new snapshot (DEC-303).
- **Server.** `main` starts it after `start` and stops it after the WM thread
  ends; a start that fails is reported and the session runs without a
  socket. Path `$ORRERY_SOCKET`, else
  `$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.sock`; parent owned by the user,
  mode 0700; socket mode 0600. orrery never removes a file it finds at the
  path. `run-session` alone removes a stale one, before
  `main`: a socket of the user's own that refuses a connection (DEC-426). One
  thread serves one request at a time: read (1 s deadline),
  parse and validate, `call-in-wm`, write (1 s deadline), close. It hands an
  accepted subscription to a thread of its own and goes on. Stop ends
  admission, unlinks the path if it is still the file this server bound, and
  joins the thread for the larger of 2 s and the two deadlines together. Then
  each subscriber writes what its queue holds and `stopping`. They share one
  `join-floor` (2 s), after which stop shuts down the connections still open.
- **Client.** `bin/orrery`, a generic shell client over `jq` and `socat`
  (DEC-119): exit 0 ok, 1 err, 2 no socket or no reply.

## Verification

| Contract | Where to check |
|---|---|
| Mailbox order, error containment and gate synchronization | `t/mailbox.lisp`, `t/gate.lisp` |
| Thread guards, plan publication and the plan before proxy destruction | `t/cell.lisp` |
| Call abandonment, calls pending at shutdown, `refresh` racing `stop`, and a call that leaves without returning (`call-unwound`) | `t/shutdown.lisp` |
| Command table, request parsing, outcomes and replies | `t/control.lisp` |
| Query fields, their encodings and the `plan` query | `t/control.lisp` |
| A process's ancestry, the window a process names, and its refusals | `t/process.lisp`, `t/commands.lisp` |
| The lock's phases, stale timers and messages; one locker after a silent noctalia | `t/lock.lisp`, `t/lock-headless.lisp` |
| Socket lifecycle, deadlines, existing paths, the client | `t/control-headless.lisp` |
| Classifying the windows in the sequence, and what a query sees | `t/classifiers.lisp`, `t/commands.lisp` |
| Events from two snapshots, their order and their lines | `t/events.lisp` |
| Subscribing, each way a stream ends, limits, a stalled client, the stop | `t/subscribers.lisp` |
| The stream against scripted commands on a real headless river | `t/events-headless.lisp` |
| Size proposals at clients and recovery when the harness chooses `skip-event` | `t/arrangement.lisp` |
| Stop from an eating mode, including injected failures in cancellation and reconciliation | `t/modes-headless.lisp` |
| Chrome request order, cleanup and faults against a real headless river | `t/chrome-headless.lisp` |
| Identifying outputs, the area and plan of each, the `outputs` query | `t/output-identity.lisp`, `t/monitor.lisp`, `t/monitor-model.lisp`, `t/outputs.lisp` |
| Displays that come and go: the worked cases, and random sessions | `t/displacement-model.lisp`, `t/displacement.lisp`, `t/display-properties.lisp` |
| Two outputs against a real headless river: unplugging, a restart, the cut | `t/outputs-headless.lisp` |
| Package and source dependencies, and the facade | `t/layers.lisp`, `just lint` |

The headless tests use one seat. Running with the debugger disabled and the
50 ms p95 target for key-bound focus and context switching (PRD-001 REQ-023)
still need evidence.

**Known limits.** Two holds that change in one sequence give one message. Popups
are not cut at an output's edge. A shadow that would reach in from a window wholly
outside is not drawn. No real cable, dock or sleep has been tried (CHR-063).

## Decisions

SPEC-001 is the container-level spec. It descends directly from PRD-001 by
the user's decision on 2026-12-04. SPEC-002 is its child, and the input
spec, SPEC-006, is at the same level.

The WM process owns cell storage and the lifetime of the plan's window
proxies. The arrangement engine owns the plan value and its computation.
The order of the current manage steps is design prose. A later slice can
change the order if it preserves the requirements.

## Concerns

- **Thread ownership (REQ-027).** The shared objects are named: the mailbox,
  the gate, reply coordination, the restart-state handoff (immutable values
  only), the saver's set-aside mark (REV-023), each subscriber's change queue
  (immutable values only), the control server's list of subscribers
  (REV-038), the wakes, which hold only when to wake and
  whether to tick (REV-041, REV-071), and the project host's lock and gate, beside the registry's own
  immutable snapshots (REV-057). Startup and shutdown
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
  dispatch and retaining a working connection. Under `main`, the session
  debugger hook skips the failing event, or ends the WM thread when there
  is none to skip (IMP-005). The on-screen notice REQ-021 asks for is
  planned.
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
