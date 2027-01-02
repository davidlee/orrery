# Architecture

A tour for anyone reading or changing the code. The decisions behind it are
recorded as ADRs (architecture decision records), linked from the
[README](../README.md#specifications-and-decisions).

## Who does what

river is the compositor: it draws, handles input and owns the Wayland
connection to every client. It has no opinions about where windows go. orrery
is a separate process that supplies those opinions over river's
`river-window-management-v1` protocol: layout, focus, key bindings, borders.

## Layers

The source is six layers, one package and one directory each (ADR-003). A
layer may use the ones below it and nothing above; `just lint` fails on an
upward reference. The `orrery` package on top is a facade with no code of its
own. It re-exports what you use from the REPL and your init file.

```
 orrery            facade: the REPL API
   │
 orrery.commands   L5  commands and the default keymap
 orrery.session    L4  WM thread, control socket, saved state, keymap editing
 orrery.river      L3  protocol events → WM state
 orrery.wm         L2  WM state, seats, manage and render steps
 orrery.model      L1  pure data: geometry, rules, layout tree, keys, keymaps, styles, chrome
 orrery.foreign    L0  libxkbcommon, cairo, shared memory, statx
```

Beside the layers is a library of its own, `orrery.projects`, which holds the declared
[projects](projects.md). orrery uses it, and it knows nothing of orrery.

The weight is deliberately at the bottom. L1 is pure functions over plain
values, where the decisions are made and where most of the tests are. The
layers above apply those decisions to river and stay thin.

## One thread owns the state

river accepts window-management changes only inside a *manage sequence*: the
stretch between its `manage_start` event and orrery's `manage_finish` request.
orrery leans into that. One thread, the WM thread, owns all window-manager
state, and it touches that state only inside a manage sequence (ADR-002).

```
 REPL thread (SLY)                     WM thread ("orrery")
 ─────────────────                     ─────────────────────────────────
 (defun my-rule ...)                   loop: wl_display_dispatch
 (orrery:refresh) / call-in-wm           manage_start → run mailbox,
   ├─ mailbox ← closure                    reap closed, adopt new,
   └─ manage_dirty + flush ──river──►      lay out, focus → manage_finish
                                         render_start → node positions
                                           → render_finish
 key press ──river──► pressed on a binding object → manage sequence
                        → the key's command runs on the WM thread
```

Every other thread (the REPL, the control socket) gets work done by posting a
closure to a mailbox and sending river `manage_dirty`, which any thread may
do. river answers with `manage_start`, the WM thread wakes, and the closure
runs. `call-in-wm` is that, plus waiting for the result. An error in the
closure is signalled again in the caller, so a REPL mistake stays in the REPL.

One thread, the wake service, wakes orrery when no event will. It sends river
`manage_dirty` at each instant `wake-at` was given, such as the end of a new
window's wait for its claim, and sixty times a second while render says that a
strip slides or a fold moves. It posts no closure: the WM thread reads the clock
and works out what is due and where the strip is. What `call-at` was given, such
as the end of the time a screen locker has, is called in that sequence. If the
service fails, strips jump to their place, windows are placed without waiting, a
message stays until the first render after its time, such a call is made at once,
and nothing else changes.

orrery tells the user something outside a reply through `report-to-user`: a line
on stderr, and on screen a noctalia notification. When noctalia is missing, fails
or does not answer within a second, orrery shows its own message instead: one line
in a box near the top of the display with the keyboard, above all windows, for four seconds or until
a newer one. An urgent report, such as that passthrough has started, is shown that way
in noctalia's Do Not Disturb too. With `*show-context-name*` set, the name of a context switched to is
shown the same way, in noctalia's on-screen display and with no line on stderr,
and so is a display that is held or let go.

```
 report-to-user ──► noctalia ──ok──► its notification
                       │ missing, failed, silent, or urgent in Do Not Disturb
                       └──► post to WM thread ──► show-message ──► chrome item
                                                   (wake-at its end)
```

`lock-session` asks noctalia to lock, and starts swaylock once when noctalia
fails or river has not said within two seconds that the session is locked. After
two more, a message says that it is not confirmed.

Keys work the same way. Each seat's keymap is reconciled with river's binding
objects on every manage step, and a press runs its command on the WM thread,
acting on the seat that pressed it.

A handler that fails offers a `skip-event` restart, and `manage_finish` and
`render_finish` are always sent, so a bug can't leave river waiting. Started
from a REPL, a bug pauses orrery in the debugger. Running as the session's
window manager it's recorded and skipped instead (see
[session](session.md#when-something-goes-wrong)).

## Layout is a tree; geometry is derived

A *cell* is one context on one display (ADR-005), and each cell holds a layout
tree (ADR-004). A container in the tree has a rule, a plist of params and
weighted children, each a window or another container.

A rule is a pure function from `(children params rect active)` to one
placement per child. A *plan* step walks the tree, calls the rules and
produces integer rectangles, and that plan is what gets sent to river. Nothing
stores geometry: it's recomputed from the tree.

The tree names its rules by symbol rather than holding the functions. That's
what makes live editing work: redefine the function, call `(orrery:refresh)`,
and every container using it lays out again. See [layout](layout.md) for
writing one.

While a [strip slides](layout.md#scrolling-strips), the stored plan already has
it at its new place. What is drawn, and what the pointer hits, is the *frame
plan*: the stored plan with its tiles shifted by what is left of the slide. It is
worked out when read, and never stored.

The tree, its rectangles and the plan are immutable values. An edit builds a
new tree.

## Displays

river's *output* is a display while it is connected. orrery's *monitor* is its own record
of a display, and outlives the cable: what the display was called, whether it is
[held](outputs.md#holding-a-display), and its pad. Every context, the pins and the pads too,
has one cell for each monitor.

```
 context "web" ──┬── cell ── monitor DP-1 ── output
                 └── cell ── monitor DP-2    (unplugged)
```

The monitors are kept in order of use. The focused one, which has the keyboard, is the first
that is connected. Which context a monitor shows is worked out when asked: the one it holds,
or else the context last switched to.

Near the start of each manage sequence, before the mailbox runs, `settle-monitors` compares
the monitors with the outputs. It gives each output its monitor, moves the windows of a monitor
that lost its output to another's cells, and returns them when it has one again. Each cell
records what it is owed and what it owes, so an
[unplug and a return](outputs.md#unplugging-a-display) lose nothing, a restart between them included.

## Files

| file | role |
|---|---|
| `src/packages.lisp` | one package per layer, plus the `orrery` facade |
| **foreign** (L0) | |
| `foreign/xkb.lisp` | libxkbcommon keysym lookups |
| `foreign/cairo.lisp` | cairo bindings, for painting chrome |
| `foreign/shm.lisp` | shared-memory pools, for chrome buffers |
| `foreign/statx.lisp` | a file's type, device, inode and ctime |
| **model** (L1) | |
| `model/lists.lisp` | list helpers |
| `model/geometry.lisp` | `rect` in exact rationals, weighted splits |
| `model/side.lisp` | the side vocabulary: which way a side points along an axis |
| `model/rule.lisp` | `placement` and `rule-traits`: what a rule declares about itself |
| `model/rule-defaults.lisp` | what each rule's params are where a container stores none |
| `model/tree.lisp` | `container`, `child`, tree queries and edits |
| `model/builtin-rules.lisp` | the built-in rules and their traits |
| `model/plan.lisp` | evaluates a tree into a plan |
| `model/camera.lisp` | where a scrolling strip is seen from |
| `model/animation.lisp` | how a strip slides: an offset that eases to 0, and when the next tick is due |
| `model/selection.lisp` | the selection: a level above the focus, and a run of siblings |
| `model/monitor.lisp` | which output is which monitor, which monitor is focused, and the step from one display to the next |
| `model/displacement.lisp` | what moves to another display's cell when a display goes, and what comes back |
| `model/direction.lisp` | directional moves through the tree |
| `model/neighbour.lisp` | directional focus: the nearest visible window on a side |
| `model/resize.lisp` | moving an edge, climbing to the ancestor that owns it |
| `model/gesture.lisp` | what a press and a release on a bar mean: a click, a double-click, or nothing |
| `model/drag.lisp` | a pointer drag as a value, and the resize edits it makes |
| `model/focus-history.lisp` | per-seat most-recently-used lists |
| `model/switch.lisp` | a pending window switch: a snapshot of the history and a position in it |
| `model/keys.lisp` | `parse-key` and the key type |
| `model/keymap.lisp` | immutable keymaps |
| `model/mode.lisp` | mode decisions: when a mode leaves, which keys it swallows |
| `model/reconcile.lisp` | which binding objects to create and destroy |
| `model/style.lisp` | `ring`, `style`, colours |
| `model/chrome.lisp` | the chrome a plan and a style call for (rings, tab bars, the selection outline), and its diff against what's on screen |
| `model/ids.lisp` | short random ids |
| `model/attributes.lisp` | the attribute record of a window or a context, and its JSON |
| `model/control.lisp` | the socket's requests, replies, argument parsers and command-table value |
| `model/restart-state.lisp` | encoding and decoding the saved state |
| `model/events.lisp` | the event stream: its vocabulary, the events between two snapshots, and an event as a line of JSON |
| `model/mailbox.lisp` | the mailbox other threads post to |
| `model/handoff.lisp` | what one thread waits for from another: the newest snapshot, for the saver, and a subscriber's queue of changes |
| `model/wakes.lisp` | when orrery is to wake itself: the instants set, and whether something ticks |
| `model/lock.lisp` | the attempt to lock the session: what follows a press, a lock and a time that is up |
| `model/gate.lisp` | guards a resource one thread tears down while others use it |
| **wm** (L2) | |
| `wm/proxies.lisp` | making a protocol object at most once, and releasing one by its version |
| `wm/cell.lisp` | the cell (tree and plan), `edit-tree`, `*default-rule*`, `*rules*`, `*style*`, `*new-window-policy*` |
| `wm/context.lisp` | contexts: the sequence, the overlays, and the operations on them |
| `wm/monitor.lisp` | monitors: their order of use, which is focused, and what each shows |
| `wm/displacement.lisp` | `settle-monitors`: applies the two model files to the cells as displays come and go |
| `wm/embeds.lisp` | what an embed resolves to: what a cell shows, and where an item it shows is stored |
| `wm/tiers.lisp` | what each display shows: its cells, layers and tiers, and the windows each cell owns |
| `wm/pads.lisp` | pads, showing and hiding a tier, and settling the seats after it |
| `wm/membership.lisp` | minimising, and putting windows in contexts, taking them out and moving them |
| `wm/workspaces.lisp` | publishes contexts to bars as workspaces |
| `wm/seat.lisp` | seats, focus, `*root-keymap*` |
| `wm/bindings.lisp` | reconciles binding objects; runs presses |
| `wm/mode.lisp` | modes on seats: entering, leaving, the effective keymap |
| `wm/drag.lisp` | the pointer drag session |
| `wm/paint.lisp` | paints a chrome item with cairo |
| `wm/chrome.lisp` | applies chrome operations; owns the buffers |
| `wm/restore.lisp` | applies a saved state at the start of a manage sequence |
| `wm/wm.lisp` | WM state, `*wm*`, the manage and render steps |
| **river** (L3) | |
| `river/river.lisp` | thin adapters from protocol events to `wm/` |
| **session** (L4) | |
| `session/session.lisp` | connecting, the WM thread, `start`, `stop`, `refresh`, `call-in-wm`, `spawn` |
| `session/main.lisp` | the entry point as session WM: slynk, the init file |
| `session/reports.lisp` | what the user is told outside a reply, by noctalia or by orrery's own message |
| `session/lock.lisp` | locking: runs the lockers of an attempt, and says what failed |
| `session/wake-service.lisp` | the wake service: the thread that asks river for a manage sequence when a wake is due |
| `session/skipping.lisp` | the debugger hook that keeps the WM thread out of the debugger |
| `session/keymaps.lisp` | `bind`, `bind-keys`, `unbind`, `defkeymap` |
| `session/command-table.lisp` | `defcommand`, `defquery`, `define-parameter-type` |
| `session/control.lisp` | the control socket server: requests, replies and subscribing |
| `session/subscribers.lisp` | the event stream's subscribers: the thread that writes to one, what feeds its queue, and their end at a stop |
| `session/programs.lisp` | finding programs, and checking what `spawn` is to launch |
| `session/projects.lisp` | loads the project declarations off the WM thread, and says what came of it |
| `session/runtime-files.lisp` | names of the files kept in `XDG_RUNTIME_DIR` |
| `session/restart-state.lisp` | the state file: its path, reading it, writing it |
| `session/saver.lisp` | the thread that writes the state file |
| **commands** (L5) | |
| `commands/commands.lisp` | most of the commands |
| `commands/outputs.lisp` | the commands that name a display, `toggle-hold`, and crossing to the next display by direction |
| `commands/tiers.lisp` | the commands that show and hide a tier, and `pin` and `unpin` |
| `commands/minimise.lisp` | `minimise`, `minimise-tier`, `restore-last` and `detach-minimised` |
| `commands/pads.lisp` | pad definitions and the pad commands |
| `commands/projects.lisp` | the project of a context: its commands, queries and pickers |
| `commands/applications.lisp` | the terminal, editor and file manager, and the commands that open them |
| `commands/file-actions.lisp` | the project file picker, and what to do with a file |
| `commands/keymaps.lisp` | the default keymap and its modes |
| `commands/queries.lisp` | the socket's queries |
| **elsewhere** | |
| `bin/orrery` | the command-line client |
| `bin/orrery-project-files` | lists a project's files for the picker |
| `projects/` | the project library: declarations, the registry, lookups and exports |
| `scripts/session` | what river runs to start orrery from a checkout |
| `packaging/` | the release archive, the saved image, the session supervisor and the example files (see `packaging/README.md`) |
| `vendor/` | cl-wayland-client and its build helper, patched (see `vendor/README.md`) |
