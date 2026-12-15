<!-- doctrine:section sec-1 -->
## What changes, and where the boundary sits

A program connects to orrery's control socket, sends `{"cmd":"subscribe"}`, and
reads one JSON line for each thing that happens: first a `snapshot` of the
current state, then events. Today the socket answers one request and closes, and
a program that wants to follow the WM has to poll.

```mermaid
flowchart LR
  subgraph wmt[WM thread]
    manage --> publish["publish-state<br/>(old, new)"]
  end
  publish --> saver["saver<br/>skips a change to<br/>nothing it saves"]
  publish --> q1["change queue"]
  publish --> q2["change queue"]
  subgraph t1[subscriber thread]
    q1 --> e1["change-events"] --> w1["encode, write"]
  end
  subgraph t2[subscriber thread]
    q2 --> e2["change-events"] --> w2["encode, write"]
  end
```

The parts, by layer (ADR-003):

| layer | part | file |
|---|---|---|
| L1 | snapshot facts and the two equalities | `src/model/restart-state.lisp` |
| L1 | the queue between two threads | `src/model/handoff.lisp` |
| L1 | old and new snapshot to events; events to JSON | `src/model/events.lisp` (new) |
| L1 | the `subscribe` request | `src/model/control.lisp` |
| L2 | gathering the new facts | `src/wm/restore.lisp`, `seat.lisp`, `wm.lisp` |
| L3 | river's layer-focus events | `src/river/river.lisp` |
| L4 | subscriber threads, start and stop; the init-file load | `src/session/subscribers.lisp` (new), `control.lisp`, `main.lisp`, `saver.lisp` |

Out of scope: a subscribe mode for the `orrery` command (IMP-156), panopticon's
adapter (its own repository), and events for fullscreen, maximise, and pads and
pins shown or hidden (IMP-159).

<!-- doctrine:section sec-2 -->
## The snapshot

`publish-state` runs at the end of every manage sequence, builds a snapshot of
the WM's state, and calls each state subscriber with the old and the new one
when they differ (DEC-196). Today the snapshot holds what a restart needs. It
gains what the stream needs (DEC-297).

### New facts

| fact | where it is held | source |
|---|---|---|
| a window's title and app id | `live-window-facts`, which includes `window-facts` | the window's slots |
| the keyboard: window, context id, `layer` and `locked` flags | snapshot slot `keyboard` | the primary seat's `keyboard-window`, the context of its `keyboard-focus`, the seat's layer state, and `wm-locked-p` |
| start time, restored or not, config load time | snapshot slot `run` | new WM slots |

`live-window-facts` follows the precedent of `live-context`, which includes
`context-facts`: the plain struct is what the file and the WM share, the live one
adds what only the running WM has. The decoder still makes `window-facts`. The
file format and its version do not change.

### Two equalities

- `snapshot-equal` compares everything, and decides whether to publish.
- `same-saved-state-p` is today's `snapshot-equal`: it compares what the file
  holds. `snapshot-equal` is that and the new facts.

`saver-subscriber` puts the new snapshot into the handoff only when `old` is NIL
or `same-saved-state-p` is false. A title change is then published and not
written. Skipping is safe: the saver already has, or has written, a snapshot with
the same saved facts.

Each comparison walks lists, never trees: trees compare with `eq`, as now. The
publish point can run after the stack was exhausted, so nothing here recurses
over data.

### The keyboard

The fact says who has the primary seat's keyboard (DEC-300, DEC-305). A pure function,
`keyboard-fact`, takes the first case that holds. `state-snapshot` calls it with the
windows it has gathered. The window is the one river last gave the seat's keyboard, as far
as orrery knows, which is not always the one orrery wants (below). The context is the one
whose cell `keyboard-focus` answers, by its id, or NIL when there is no seat. When the fact
names a window that is not the one `keyboard-focus` answers, the context is instead the first
that holds that window, the current one if it does, or NIL when none does.

| case | window | `layer` | `locked` |
|---|---|---|---|
| the session is locked | none | false | true |
| a layer surface has the keyboard | none | true | false |
| the window river last gave the keyboard is among the snapshot's windows | that window | false | false |
| otherwise | none | false | false |

The last case covers an empty focus, once river has been sent `clear_focus` (ISS-041 is the
exception: orrery sends none, and the window keeps the keyboard), and a window the snapshot
leaves out: one river has closed and orrery has not yet dropped, as in the sequence that only
stops, or one without an identifier (river's window management before version 4).

**Who river gave it to.** Orrery's wish is not enough: a sequence can end before `send-focus`,
and river can hold or drop a request (RV-186 F-1, F-7, F-8, F-9). A seat also gains two slots.
`requested-focus` is the focus sent and not yet settled: a window, NIL for `clear_focus`, or
`:none`. `keyboard-window` is the window river last gave the keyboard, or NIL. `send-focus`
writes the first. `manage`'s cleanup calls `settle-keyboards` just before `publish-state`, so
it runs however the sequence ends, as river's `manageFinish` does (`Seat.zig`). For each seat a
pure function, `keyboard-window-after`, takes the first case that holds:

1. The session is locked: nothing changes, and the request is held for the unlock.
2. An exclusive surface has the keyboard: no window, and the request is dropped.
3. There is a request: the window it named, or none.
4. A non-exclusive surface has the keyboard: no window.
5. Otherwise nothing changes.

"Locked" here is `river-locked-p`, a WM slot that the lock events write as they arrive.
`wm-locked-p` comes through the mailbox and can be a sequence late. A surface that takes the
keyboard also sets `keyboard-window` to NIL at once. The rule copies a river function, and no
test fails if river changes it.

**The lock.** River sends `session_locked` or `session_unlocked` before the
`manage_start` of a sequence. Each posts an item that sets `wm-locked-p`, and the
sequence runs its mailbox first, so the flag is current when the snapshot is gathered
at the end. If an earlier item unwinds the mailbox, the flag is set in the next
sequence, which orrery then asks for.

**The layer surface.** A seat gains a `layer-focus` slot, which holds what river last
said: `:exclusive`, `:non-exclusive`, or NIL after `focus_none`. While the session is
unlocked, a surface has the keyboard when the slot is not NIL.

In one case the fact is late by one sequence. When orrery sends a focus while a
non-exclusive surface has the keyboard, or asks for it, river gives the keyboard to the
window, and sends `focus_none` in the next sequence, which it starts itself (`Seat.zig`,
`manageFinish`). Until then `layer` is true. The same holds at the unlock for a focus sent
to take the keyboard from such a surface under the lock.

`send-focus` must not clear the slot to avoid this. River reports only a change of kind
(`LayerShellSeat.zig`), so if a second non-exclusive surface took the keyboard before that
next sequence, nothing would set the slot again.

Nothing else about focus changes: `send-focus` sends what it sends today, and
`focused-window` answers what it answers today.

**Known limits.** River does not announce a surface that already has the keyboard when
orrery starts. The first focus that orrery sends takes it from a non-exclusive surface. An
exclusive one keeps it, and `focus` names orrery's focused window until that surface closes.

At an unlock river clears the keyboard focus (`LockManager.zig`), and gives it to a
window only on a request from orrery. An unlock alone makes orrery send none (ISS-039).
So unless one was sent under the lock, `focus` names orrery's focused window, which does
not have the keyboard, until orrery next sends a focus.

At a lock `focus` is late. River takes the keyboard at once, and sends `session_locked` only
when every output shows the lock screen or a blank (`LockManager.zig`; RV-186 F-2). Until then
`focus` can name a window, with `locked` false.

When a second non-exclusive surface opens and closes between two sequences while a first has
the keyboard, river sends `focus_none`. `focus` then names no window, with `layer` false, though
the first surface still has the keyboard. River does not name the surface, so orrery cannot know.

### The run

- `started`: set when the WM is made.
- `restored`: true once a saved state has been installed.
- `config-loaded`: the time the init file last loaded completely, or NIL.

`load-init-file` runs on the main thread at startup, or on a REPL thread. After a
complete load, when a WM is running, it posts an item that sets the slot and asks
for a manage sequence, as `release-restore-hold` does. The load at startup is
posted before the hold is released, so the first publish already has it and no
event is sent for it. A load that fails part way sets nothing: it is reported on
standard error, as now.

<!-- doctrine:section sec-3 -->
## From two snapshots to events

`change-events` is a pure function in `src/model/events.lisp`: old and new
snapshot in, a list of events out. With a NIL `old` the answer is one `snapshot`
event. An event is its name and a plist of facts.

### What is compared

| event | condition |
|---|---|
| `config_loaded` | the config load time differs |
| `context_opened`, `context_closed` | a context id is only in new, or only in old |
| `context_renamed` | same id, different name |
| `contexts_reordered` | the sequence contexts in both snapshots are in a different order |
| `window_opened`, `window_closed` | a window is only in new, or only in old |
| `window_title` | the title differs |
| `window_changed` | the app id or the attributes differ |
| `window_attached`, `window_detached` | a window in both gained or lost a context |
| `layout_changed` | a context in both has changed containers (below) |
| `context_switched` | the current context differs |
| `focus` | the keyboard's window, context, `layer` flag or `locked` flag differs |

- **Sequence order** is the `:sequence` contexts sorted by ordinal. Opening or
  closing a context moves others' positions, and that is not a reorder.
  `contexts_reordered` lists every sequence context of the new snapshot.
- **The current context** is the first `:sequence` context: the snapshot lists
  them most recently used first.
- **A window's contexts** are those whose tree or floating list holds it.
- **A window that river has not identified** is in no snapshot, so it has no
  event.

### Changed containers

Two trees that are `eq` have no changes. Otherwise both trees' containers are
indexed by id, and a container of the new tree is listed when it is not in the
old one, or when its rule, its params, its children or their weights differ. A
child container counts by its id and a child window by identity, so a container is
not listed because something deeper changed (DEC-301). Marks are not compared:
what they say belongs to IMP-159.

A tree that changed only in its marks has an empty list, and then there is no
event. A window that opens in the tree of a context in both snapshots changes the
container it lands in, so `layout_changed` accompanies its `window_opened`. A context
that is itself new sends no `layout_changed`. Its containers, like those of the
contexts in the opening `snapshot` line, are available from the `tree` query.

### Changes that send no event

These are published, and a subscriber is told nothing:

- marks, a window's fullscreen and maximise requests, and the current pad or its being
  shown (IMP-159);
- a context's new-window policy, and that it has been visited;
- a floating window moved, resized or restacked (DEC-304);
- the remembered order of focus and of contexts, when neither the keyboard nor the
  current context moves.

Two more changes are told only in part. A container that leaves a tree is not named: the
one it left is listed, because its children changed. The new positions of other contexts
after one opens or closes are not sent, so a client that shows positions counts again.

A container that becomes a context's root without changing itself sends no `layout_changed`
(IMP-165). No shipped command does this; a function that a user's config gives to `edit-tree`
can.

`docs/control-socket.md`, the stream's account, has the list and the first two of these three.

### Order

Within one change: `config_loaded`; contexts opened, then windows opened; then
renamed, reordered, title, changed, attached, detached, layout; then windows
closed, then contexts closed; then `context_switched`; then `focus`. Whatever
`focus` names has been described by the time it arrives. A closed window's or
context's facts come from the old snapshot, all others from the new one.

orrery keeps one blank context at the end of the sequence. Using it opens the next
one, and leaving contexts blank closes them, so these events are more frequent
than named contexts suggest. They are reported as they happen.

<!-- doctrine:section sec-4 -->
## The wire

### The request

```
{"cmd":"subscribe"}                                    every event
{"cmd":"subscribe","events":["focus","context_opened"]}  these events
```

`subscribe` is a reserved name (DEC-109): adding a command or query whose wire
name is `subscribe` to the table is an error. `parse-request` answers a
`subscription` for it, beside today's `request` and `request-error`.

| problem | reply, then close |
|---|---|
| a key other than `cmd` and `events`; `events` not a non-empty array of strings | `malformed` |
| `events` on any other command | `malformed` |
| a name that is no event | `unknown-event`, naming it |
| 16 subscribers already | `too-many-subscribers` |
| no WM running, or the server is stopping | `not-running` |
| no answer from the WM, or a fault | `no-answer`, `failed` or `internal`, as today |

A subscription that is accepted has no reply of its own: the first line is the
snapshot. During startup nothing is published until the restore has settled, so
the first line waits for that. Three cases have no snapshot:

- orrery stops before the first publish: `stopping` is the first and only line;
- the restore was interrupted: orrery then publishes nothing for the rest of the
  process, and saves nothing either, so the client gets no line until `stopping`;
- the queue overflows before the subscriber's thread first takes from it: the
  connection closes without a line.

`snapshot` and `stopping` are always sent, whatever `events` says. They may be
named in it, which changes nothing.

### The lines

Every line is one object with `event` and `ts`, then the event's facts. Keys are
snake case and ids are bare strings, as in the queries (DEC-117).

```
{"event":"snapshot","ts":"2026-12-15T16:41:07.312+11:00",
 "started":"…","restored":true,"config_loaded":"…",
 "contexts":[CONTEXT…],"windows":[WINDOW…],
 "current":CONTEXT,
 "focus":{"window":WINDOW,"context":CONTEXT,"layer":false,"locked":false}}
{"event":"focus","ts":"…","window":WINDOW,"context":CONTEXT,"layer":false,"locked":false}
{"event":"focus","ts":"…","window":null,"context":CONTEXT,"layer":false,"locked":true}
{"event":"window_attached","ts":"…","window":WINDOW,"context":CONTEXT}
{"event":"layout_changed","ts":"…","context":CONTEXT,
 "containers":[{"id":"p9Lm4z","rule":"tabbed"}]}
{"event":"contexts_reordered","ts":"…","contexts":["c7Kq2x","c1Bn8r"]}
```

- `focus` is the snapshot's `keyboard` slot, not its `focus` slot, which is the saved
  history. Its `context` is null when there is no seat. It is also null when no context holds
  the window.
- CONTEXT: `id`, `name` (null when it has none), `position` (its place in sequence
  order, from 1, as in the `contexts` query, and not its ordinal; null for an overlay),
  `role` (`sequence`, `pinned` or `pad`).
- WINDOW: `id`, `app_id`, `title`, `contexts` (ids, in the `windows` query's
  order), `attributes`. A test holds these to the names the `windows` query uses.

One table in `events.lisp` gives each event's name, its fields and their types. It
is what the encoder reads, what `events` is checked against, and what the tests
iterate over. `encode-field` gains the nested types it needs, so the stream and the
queries share one encoder.

### The time

`ts` is the local time with its offset, to the millisecond (DEC-302). The WM
thread reads the clock once for each subscriber as it queues a change, so all
events of one change share a `ts`. Two subscribers' values for one change can
differ by the time between two function calls. A new subscriber's `snapshot` has
the time it subscribed, not the time of the last change; one that subscribed before
the first publish gets the time of that publish. `stopping` has the time it is written.

`started` and `config_loaded` have the same form. `config_loaded` is null until the
init file has loaded completely.

### Stability

The vocabulary is provisional until panopticon has used it for a while (DEC-304).
Events and fields may be added at any time, and a client ignores what it does not
know. `docs/control-socket.md` documents the stream and says so.

<!-- doctrine:section sec-5 -->
## Delivery

### Subscribing

```mermaid
sequenceDiagram
  participant C as client
  participant A as accepting thread
  participant W as WM thread
  participant Q as change queue
  participant S as subscriber thread
  C->>A: {"cmd":"subscribe"}
  A->>A: check the request and the limit
  A->>W: call-in-wm: add-state-subscriber
  W->>Q: put (nil, current state)
  W-->>A: added
  A->>S: hand-over: start, with the socket and the queue
  A->>A: accept the next connection
  S->>Q: take
  S->>C: snapshot
  W->>Q: put (old, new)
  S->>Q: take
  S->>C: events
```

A `subscriber` struct holds the socket, its stream, the queue, the wanted events, the
thread, and its server. The control server holds the list of subscribers under its
existing lock. Only the accepting thread adds to it, so a place found free at the check is
still free at the hand-over.

`serve-request` parses the line. A subscription takes the steps below, and any other
request goes to `answer`, which still makes exactly one reply line.

1. **Check** the event names and the limit.
2. **Add the state subscriber** through `call-in-wm`, with the server's call timeout.
   From here the queue holds every change. The state subscriber puts each change into
   the queue, and removes itself from the WM when it finds the queue closed.
3. **Hand over**, in one hold of the server's lock: refuse if the server is stopping;
   start the subscriber's thread; add the subscriber to the list; clear the server's
   served-connection slot.

The thread starts only once the state subscriber is added, so the accepting thread owns
the socket on every failure. It closes the queue, writes the error and closes the
connection, as for any request. Closing the queue is all there is to undo, here and on
every later way out: if a state subscriber was added, the next change published removes
it. A thread that cannot be started leaves the list and the slot as they were.

After the hand-over only the subscriber's thread closes the stream and the socket.
The cleared slot is what tells `serve-connection`'s cleanup to leave both alone.

A stop waits about 2 s for the accepting thread, and a `call-in-wm` may take 5 s. Stop
then shuts the connection down and goes on, as it does for any request in flight. When
the call returns, the hand-over is refused as above. The client sees the
connection close without a line, or `not-running` when the stop was still waiting.

### The queue

`change-queue` waits as `handoff` does, the one-slot box between the WM thread and the
saver. A new struct, `waitable`, takes over `handoff`'s lock, its waitqueue and the loop of
`await-handoff`, and both include it. A change queue adds two slots: its changes, oldest
first, and why it closed, which is NIL while it is open and then `:overflowed`,
`:finishing` or `:ended`. The first close stands.

- **Put** adds a change and answers true. The put that brings the queue to 1024 changes
  closes it as `:overflowed`, discards all of them and answers NIL. After a close a put
  does nothing and answers NIL. It never waits beyond the lock, which is only ever held
  to read or write the slots.
- **Take** waits for a change or a close, empties the queue in one step, and answers
  the changes and the reason, NIL while the queue is open. The reader works through a
  batch without holding the lock.

### The subscriber thread

It takes a batch, and for each change works out the events, keeps the wanted ones, and
writes them. Each line has the server's write deadline (1 s) to itself, as a reply
does. A client therefore misses nothing between the lines it has read. The thread ends
when:

| cause | last line | what the client does |
|---|---|---|
| the server stops | `stopping`, if the client takes all that is queued within the stop's bound; else none | reconnects when orrery is back |
| a line passes its 1 s deadline | none | reconnects, gets a new snapshot |
| the queue overflowed | none | the same |
| the client has gone (broken pipe) | none | |
| a fault in working out or encoding events | none; reported on standard error | the same as a drop |

"None" means that the stream ends after some event, perhaps in the middle of its line.
A client that reads slowly but steadily misses no deadline: its queue overflows, or a
stop ends it without `stopping`.

On every way out the thread closes the queue as `:ended`, leaves the server's list, and
closes the stream and then the socket. A fault in one step does not skip the next. It
leaves the list first, under the lock: stop may shut down the socket of any subscriber
still listed, and a closed descriptor's number can already belong to something else. It
closes the stream with `:abort`, so as not to wait on a client that is not reading.

**Known limit.** A client that left is noticed at the next write. One that asked
only for rare events can keep its place among the 16 until one of those happens.
Reading the socket for its end would notice sooner, but would also drop a client
that closes only its sending side, as `socat` does when its input ends.

### Stopping

`stop-control-socket`:

1. ends admission, removes the socket file and joins the accepting thread, as today,
   shutting down the connection it still serves if the join runs out of time; no
   subscriber is added after admission ends;
2. closes the queue of every subscriber listed, as `:finishing`: each thread writes
   what is left, then `stopping`, then closes;
3. joins their threads within one shared `join-floor` (2 s);
4. under the lock, shuts down the connection of any still listed; it then reports this
   and answers NIL, as for a request in flight;
5. closes the listener.

On a planned stop `main` does this after the WM thread has ended, so every publish is
already queued. When `main` unwinds (a SIGTERM, say), or the stop comes from the REPL
or a test, the WM can still be running. A change published after step 2 is then not
sent, and `stopping` is still the last line. One case is an exception: a second SIGTERM during
`main`'s cleanup can cut the stop short, as when river itself ends (ISS-043; that river's
end is this case is inferred). The client then sees only the connection close, which it treats
as any ended stream.

A subscriber does not move to a new WM. If one is started from the REPL under the same
server, the old subscriber gets nothing more until the server stops.

Two server settings are new: `*subscriber-limit*` (16) and `*queue-limit*` (1024).
Like the others they are read once, at the start of the server.

<!-- doctrine:section sec-6 -->
## Verification

| level | what it shows |
|---|---|
| pure, L1 | Each event in the table, from a pair of snapshots that differ in that one fact. The `snapshot` event's facts, `started` and `restored` included. No event for each of the changes listed as sending none. `layout_changed` for a window opened in a known context, and not in a new one. The keyboard fact in each of its cases. The order within one change. An opened or closed window sends no attach or detach. A window moved between contexts. A change deep in a tree lists one container. Encoding: null, false and empty list; the window field names against the `windows` query's; a context's position when the ordinals have a gap. Parsing: each refusal. The time format at positive, negative and half-hour offsets. |
| queue, L1 | Order kept. Overflow closes and discards. Taking after a `:finishing` close gives what was left, and the reason. A put after a close does nothing and answers NIL, and a second close keeps the first reason. |
| WM, no river | A title change publishes once. The saver writes nothing for it, and still writes for each saved fact. The keyboard fact after each of river's three layer events; a focus that orrery sends does not change the layer state; a lock and an unlock, each with and without a layer surface; a focused window that is closed but not yet dropped, in the sequence that stops; one without an identifier. An init-file load sets its time, and a failing one does not. |
| server, no river | A subscriber and request-reply clients at once. Each way out in the delivery table. The 17th subscriber. `snapshot` and `stopping` arrive whatever `events` names. `stopping` is the last line, and the only one before a first publish. A subscribe that fails (no WM, no answer in time, a thread that cannot start) gets its error, and leaves no thread, open socket or listed subscriber, nor, after the next change published, a state subscriber. The same, once the call has returned, after a stop with a subscribe in flight, within the stop's bound and past it. A stop under a live WM: after the next change published, no state subscriber is left. A client that reads slowly but steadily: a batch that takes longer than the deadline still arrives whole, and a stop shuts the connection down. The events of one change share a `ts`, and a later subscriber's `snapshot` has a later one. A stalled subscriber delays neither the WM thread, another subscriber, nor a stop beyond its bound. |
| headless river | One test: a subscriber records the stream while a script of commands runs, and the events match the commands (PRD-001's verification basis for REQ-026). |

- **The test that would fail today:** set a window's title, run a manage sequence,
  and expect a `window_title` line.
- **The stall test** lets a client stop reading while titles change, and measures
  the WM thread's time in `publish-state` by what it does (no write, no wait), not
  by a clock.
- Shared support goes in `t/fixtures/`: a snapshot pair differing in one fact,
  built on `snapshot-with`, and a line-reading subscriber client beside
  `with-socket-client` (STD-003).
- The helpers in `t/fixtures/restart-state.lisp` rebuild values slot by slot, and would
  drop the new facts without a failure. `snapshot-of` and `snapshot-with` gain
  `keyboard` and `run`; `window-facts-of` and `facts-with` make `live-window-facts`,
  with title and app id. A test changes each new fact through them and expects unequal
  snapshots.
- The two new settings each add a row to `scripts/perturb-defaults.lisp` (STD-001).
- Done when the gate and the default-perturbation run are green (POL-001, POL-002).
- **By hand:** connect with `socat` in the live session, and watch a context switch,
  a launcher, a spinner, a lock and unlock, and an orrery restart.

<!-- doctrine:section sec-7 -->
## Code impact and governance

### Code

| file | change |
|---|---|
| `src/model/events.lisp` (new) | the event table, `change-events`, the changed containers, an event as a line, the time format |
| `src/model/restart-state.lisp` | `live-window-facts`; snapshot slots `keyboard` and `run`; `keyboard-fact`; `same-saved-state-p` |
| `src/model/tree.lisp` | `tree-windows` no longer recurses, as the publish point reaches it; `tree-containers` |
| `src/model/handoff.lisp` | `waitable`, out of `handoff`; `change-queue`, with its own put, take and close |
| `src/model/control.lisp` | the `subscription` request, the reserved name, nested field types |
| `src/wm/restore.lisp` | `state-snapshot` gathers the new facts; a restore marks the run as restored |
| `src/wm/wm.lisp` | the WM's run slots; `river-locked-p`; `manage`'s cleanup settles the keyboards |
| `src/wm/seat.lisp` | the `layer-focus`, `requested-focus` and `keyboard-window` slots; `keyboard-window-after`, `settle-keyboards` |
| `src/river/river.lisp` | methods for `focus_exclusive` and `focus_non_exclusive`; all three set `layer-focus` |
| `src/session/subscribers.lisp` (new) | the subscriber thread: queue to lines |
| `src/session/control.lisp` | `serve-request` parses the line, and `answer` takes the parsed request; the steps of subscribing; `serve-connection`'s cleanup leaves a handed-over socket alone; the list of subscribers; the stop |
| `src/session/session.lisp` | `post-to-manage`, out of `release-restore-hold`; `await` takes `deadline-after` and `seconds-until` from `handoff.lisp` |
| `src/session/saver.lisp` | skip a change to nothing saved |
| `src/session/main.lisp` | record a complete init-file load |
| `t/fixtures/restart-state.lisp` | the helpers carry the new facts |
| `t/control-headless.lisp` | its tests call `answer` with a line, and will pass a parsed request |
| `docs/control-socket.md` | the stream's documentation |
| `docs/architecture.md` | the file table |
| `src/packages.lisp`, `orrery.asd`, `scripts/perturb-defaults.lisp`, `README.md` | exports, files, settings, documentation |

### Binding rules

- **ADR-002, REQ-027:** the subscriber threads read only immutable snapshots. A
  window object in one is an identity, and none of its slots is read off the WM
  thread. The change queue is a new object shared between threads.
- **ADR-003:** every decision is in L1. The session layer moves lines.
- **DEC-196, QUE-010:** the state subscriber adds to a queue, or removes itself, and
  returns. It does no I/O and no nonlocal exit.

### Refinements of the decisions

- DEC-302 says `ts` is taken once per publish. It is taken once per subscriber per
  publish, so that a new subscriber's snapshot has the time it subscribed.
- DEC-298's `config_loaded` is sent only for a load that completes.
- DEC-300's `focus` also names no window when the snapshot leaves out the one that has
  the keyboard.
- DEC-305's `locked` comes before `layer`: while the session is locked `layer` is false,
  whatever layer surfaces are open.
- DEC-301 gives `layout_changed` the context's id and name. It carries the whole CONTEXT
  (id, name, position, role), as every event that names a context does (DEC-304).

### For reconcile

- SPEC-001: the control interface (subscriptions, threads), the shutdown order, the
  objects shared between threads.
- SPEC-004: the snapshot holds more than is saved; the saver's test for a change.
- REQ-027's list of shared state, and ADR-002's "Nothing else is shared".
- DEC-121: one connection at a time holds for request-reply only.
- DEC-109: the stream's lines, and the errors `unknown-event` and
  `too-many-subscribers`.
- PRD-001: OQ-8 is settled. REQ-026's status and evidence.
- SPEC-006: the seat's layer state.

