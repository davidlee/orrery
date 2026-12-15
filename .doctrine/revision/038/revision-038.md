# REV REV-038 — reconcile SL-033

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

SL-033 added an event stream to the control socket. The specs, ADR-002 and REQ-027
still describe orrery without it: one connection at a time, a snapshot that holds only
what is saved, and a list of shared objects that says "nothing else is shared". This
revision brings them up to date. It changes no rule about how orrery is built, except
that two objects join the list of what threads may share.

Not here: REQ-026 stays `pending`. Its status waits for the user's live check
(RV-199 F-7), and its second criterion names a bar, which none is yet.

## Reconcile narrative

- [RV-199 F-6] SPEC-001: the manage sequence's cleanup, the shutdown, the control
  interface, the verification table and the shared objects.
- [RV-199 F-6] ADR-002 and REQ-027: the change queues and the list of subscribers.
- [RV-199 F-6] SPEC-004: the snapshot holds more than is saved, the two comparisons,
  the saver's test. The answered open question on a second subscriber goes.
- [RV-199 F-6, F-1] SPEC-006: the seat's three new slots and the rule that settles them.
- [not in the audit brief] SPEC-006 § Concerns: it says only drags read the lock. The
  stream now reads it too.
- [RV-199 F-6] PRD-001: OQ-8 settled by DEC-304; where REQ-026's evidence is.

## Before and after

### SPEC-001

**Manage sequence, the cleanup**

Before:

```text
Every sequence, however it ends and in every stop phase, calls
`publish-state` in the cleanup of an `unwind-protect` around the whole
sequence. It builds an immutable snapshot and, when it differs from the last
one published, hands each state subscriber `(old new)`. Nothing is published
while a restore is unsettled. `publish-state` signals nothing. It and the
```

After:

```text
Every sequence, however it ends and in every stop phase, runs two steps in
the cleanup of an `unwind-protect` around the whole sequence. First
`settle-keyboards` works out which window river gives each seat's keyboard
when the sequence finishes (SPEC-006 § Which window has the keyboard). Then
`publish-state` builds an immutable snapshot and, when it differs from the last
one published, hands each state subscriber `(old new)`. Nothing is published
while a restore is unsettled. Neither step signals. `publish-state` and the
```

**Shutdown**

Before:

```text
it holds; a publish after that is lost (DEC-203, SPEC-004 § Saving).
```

After:

```text
it holds; a publish after that is lost (DEC-203, SPEC-004 § Saving). It
stops the control socket last, which ends each event stream (§ Control
interface). A second SIGTERM during this cleanup can cut it short (ISS-043).
```

**Control interface, opening**

Before:

```text
External programs reach the WM through a Unix socket (QUE-002, DEC-109,
DEC-119, DEC-121). It serves only the command table: no eval, and no text
run as code or passed to a shell.
```

After:

```text
External programs reach the WM through a Unix socket (QUE-002, DEC-109,
DEC-119, DEC-121, DEC-303). It serves the command table and a stream of
events: no eval, and no text run as code or passed to a shell.
```

**Control interface, new bullet before Server**

Before:

```text
- **Server.** `main` starts it
```

After:

```text
- **Event stream.** `subscribe` is a reserved wire name: no command or query
  may take it. Its request may name the `events` it wants. An accepted one has
  no `ok` reply: the first line is a `snapshot`, then comes a line for each
  event, and `stopping` is last when the server stops and the client keeps up.
  It adds two error names, `unknown-event` and `too-many-subscribers`. The
  events, their fields and types are one table, `*event-table*`
  (`src/model/events.lisp`), and `change-events` works them out from an old and
  a new snapshot. `docs/control-socket.md` documents them. The vocabulary is
  provisional: events and fields may be added at any time (DEC-304).
- **Subscribers.** Each has a thread and a bounded change queue (1024 changes),
  and there are at most 16. The WM thread only adds `(instant old new)` to each
  queue. A client that takes over 1 s to accept a line, or whose queue fills, is
  dropped, and it reconnects to get a new snapshot (DEC-303).
- **Server.** `main` starts it
```

**Control interface, Server**

Before:

```text
  path. One thread serves one connection at a time: read (1 s deadline),
  parse and validate, `call-in-wm`, write (1 s deadline), close. Stop ends
  admission, unlinks the path if it is still the file this server bound, and
  joins the thread for the larger of 2 s and the two deadlines together.
```

After:

```text
  path. One thread serves one request at a time: read (1 s deadline),
  parse and validate, `call-in-wm`, write (1 s deadline), close. It hands an
  accepted subscription to a thread of its own and goes on. Stop ends
  admission, unlinks the path if it is still the file this server bound, and
  joins the thread for the larger of 2 s and the two deadlines together. Then
  each subscriber writes what its queue holds and `stopping`. They share one
  `join-floor` (2 s), after which stop shuts down the connections still open.
```

**Verification, new rows**

Before:

```text
| Socket lifecycle, deadlines, existing paths, the client | `t/control-headless.lisp` |
```

After:

```text
| Socket lifecycle, deadlines, existing paths, the client | `t/control-headless.lisp` |
| Events from two snapshots, their order and their lines | `t/events.lisp` |
| Subscribing, each way a stream ends, limits, a stalled client, the stop | `t/subscribers.lisp` |
| The stream against scripted commands on a real headless river | `t/events-headless.lisp` |
```

**Concerns, Thread ownership**

Before:

```text
  the gate, reply coordination, the restart-state handoff (immutable values
  only) and the saver's set-aside mark (REV-023). Startup and shutdown
```

After:

```text
  the gate, reply coordination, the restart-state handoff (immutable values
  only), the saver's set-aside mark (REV-023), each subscriber's change queue
  (immutable values only) and the control server's list of subscribers
  (REV-038). Startup and shutdown
```

### ADR-002

**Decision, the state shared between threads**

Before:

```text
  (DEC-197); and the saver's set-aside mark. Nothing else is shared.
  (Amended by REV-023, reconciling SL-017: the original text named the
  mailbox alone.)
```

After:

```text
  (DEC-197); the saver's set-aside mark; each event-stream subscriber's
  change queue, which also carries immutable snapshots only (DEC-303); and the
  control server's list of subscribers, under its lock. Nothing else is shared.
  (Amended by REV-023, reconciling SL-017: the original text named the
  mailbox alone. Amended by REV-038, reconciling SL-033: the last two.)
```

### REQ-027

**third acceptance criterion**

Before:

```text
the restart-state handoff (immutable snapshots only, DEC-197) and the saver's set-aside mark. The control
```

After:

```text
the restart-state handoff (immutable snapshots only, DEC-197), the saver's set-aside mark, each event-stream subscriber's change queue (immutable snapshots only, DEC-303) and the control server's list of subscribers. The control
```

### SPEC-004

**What is saved, the two values**

Before:

```text
window, and focus by window. `saved-state` is what a file decodes to:
```

After:

```text
window, and focus by window. It also holds what only the event stream reads
and no file has: each window's title and app id, who has the keyboard, and
when orrery started, loaded its init file and whether it restored
(DEC-297). `saved-state` is what a file decodes to:
```

**Saving, the comparison**

Before:

```text
the pad is read from the seat's pointer (`seat-stored-cell`), because after a
close the newest history entry can be in another cell. `snapshot-equal`
compares trees, floating lists and windows by `eq`, context and window
facts by value, the focus list entry by entry (context id by value, window by
`eq`), and the pad by value. A publish with nothing changed hands
nothing on (DEC-196). Nothing is published while the restore is unsettled
```

After:

```text
the pad is read from the seat's pointer (`seat-stored-cell`), because after a
close the newest history entry can be in another cell. Two comparisons exist.
`same-saved-state-p` compares what a file holds: trees, floating lists and
windows by `eq`, context and window facts by value, the focus list entry by
entry (context id by value, window by `eq`), and the pad by value.
`snapshot-equal` is that and the facts only the stream reads. It decides
whether to publish: a publish with nothing changed hands nothing on (DEC-196).
Nothing is published while the restore is unsettled
```

**Saving, the saver**

Before:

```text
WM and stops after the WM thread ends (DEC-197, DEC-203). Its subscriber
puts each new snapshot in the handoff. The saver waits
```

After:

```text
WM and stops after the WM thread ends (DEC-197, DEC-203). Its subscriber
puts a new snapshot in the handoff when it is the first, or when
`same-saved-state-p` says it differs from the last one published. So a title
change is published and not written. The saver waits
```

**Source boundaries, two rows**

Before:

```text
tree and floating rebuild, `snapshot-equal` |
| L1 | `src/model/handoff.lisp` | the one-slot handoff |
```

After:

```text
tree and floating rebuild, `same-saved-state-p`, `snapshot-equal` |
| L1 | `src/model/handoff.lisp` | the one-slot handoff, and the change queue of the event stream (SPEC-001) |
```

**Open questions: the entry goes, since it is answered**

Before:

```text
- **A second subscriber (IMP-008).** The state feed may subscribe to the
  same snapshots. The subscriber contract is SPEC-001's.
```

After: removed.

### SPEC-006

**The seat and its focus, opening**

Before:

```text
focus history, selection, and the focus river was last sent. Only the WM
thread changes it. River's handlers post their changes to the mailbox, with
two exceptions that write at once: `removed` marks the seat removed, and
`focus_none` clears `sent-focus`.
```

After:

```text
focus history, selection, the focus river was last sent, and who river has
given its keyboard. Only the WM thread changes it. River's handlers post their
changes to the mailbox, with two exceptions that write at once: `removed`
marks the seat removed, and the three layer-focus events write the slots named
in § Which window has the keyboard. `focus_none` also clears `sent-focus`.
```

**new subsection at the end of The seat and its focus**

Before:

```text
to `:restored`, which matches neither a window nor none, so the next `send-focus` states every
seat's focus, even none (SPEC-004).
```

After:

```text
to `:restored`, which matches neither a window nor none, so the next `send-focus` states every
seat's focus, even none (SPEC-004).

### Which window has the keyboard

`keyboard-focus` is what orrery wants. The event stream's `focus` reports what
river did with it (DEC-300, DEC-305), from three more slots. They decide
nothing about what `send-focus` sends.

| Slot | Holds | Written by |
|---|---|---|
| `layer-focus` | what river last said of its layer surfaces: `:exclusive`, `:non-exclusive` or NIL | river's `focus_exclusive`, `focus_non_exclusive` and `focus_none`, and nothing else |
| `requested-focus` | the focus sent and not yet settled: a window, NIL for `clear_focus`, or `:none` | `send-focus`, after the request; `settle-keyboards` |
| `keyboard-window` | the window river last gave the keyboard, or NIL | `settle-keyboards`; the first two layer events, which set NIL |

`settle-keyboards` runs at the end of every manage sequence, however it ends
(SPEC-001 § Manage sequence). Its rule, `keyboard-window-after`, is pure and
does what river's `manageFinish` does (`Seat.zig`). The first that holds:

1. The session is locked: nothing changes, and the request is held.
2. An exclusive surface has the keyboard: no window; the request is dropped.
3. There is a request: what it named.
4. A non-exclusive surface has the keyboard: no window.
5. Otherwise nothing changes.

The rule copies a river function, and no test fails if river changes it.
```

**Concerns, Bindings under a lock (not in the brief: the slice made it untrue)**

Before:

```text
- **Bindings under a lock (RSK-007).** The WM records the lock, but only
  drags read it. Nothing on the press path checks it.
```

After:

```text
- **Bindings under a lock (RSK-007).** The WM records the lock, but only
  drags and the event stream's `focus` read it. Nothing on the press path
  checks it.
```

### PRD-001

**OQ-8**

Before:

```text
  metrics scripts are the reference consumer. Shares its form with QUE-002.
```

After:

```text
  metrics scripts are the reference consumer. Shares its form with QUE-002.
  **Resolved 2026-12-15 (user, DEC-304; delivered by SL-033), REV-038:** one
  JSON object a line on the control socket, after a `subscribe` request.
  `docs/control-socket.md` lists the events and their fields. They are
  provisional until panopticon has used them for a while.
```

**Verification basis, the state-change feed**

Before:

```text
  feed while scripted commands run, and the recorded events match the
  commands (REQ-026).
```

After:

```text
  feed while scripted commands run, and the recorded events match the
  commands (REQ-026): `t/events-headless.lisp`. `t/subscribers.lisp` shows
  that a stalled subscriber delays nobody.
```
