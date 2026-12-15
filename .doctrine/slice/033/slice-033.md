# Event stream: external programs subscribe to WM events over the control socket

## User Impact

A program connects to the control socket, subscribes, and receives one JSON
line for each thing that happens in orrery: focus, windows opening and closing,
context changes, layout changes, the WM starting and stopping. Usage metrics
(panopticon) and bar widgets need no polling.

## Context

Delivers REQ-026 (state-change feed for external programs), from IMP-008. The
socket and its wire exist (SL-011, DEC-109). The publish point exists (SL-017,
DEC-196): `publish-state` hands subscribers the old and the new state snapshot
at the end of each manage sequence that changed it.

Agreed with the user, 2026-12-15:

- **Events, not repeated query results.** QUE-002 § Settling described umbriel's
  form: a full snapshot per change, which each client diffs. This slice departs
  from that: orrery diffs once, with the old and new state in hand. The first
  line is still a snapshot, so a client that connects late or reconnects has the
  full state.
- **The consumer is ours too.** Panopticon gets an orrery adapter in its own
  repository. Its other adapters (sway, niri, umbriel) are unaffected.
- **The CLI is separate** (IMP-156).

## Scope & Objectives

1. `{"cmd":"subscribe"}` on the control socket opens a long-lived connection:
   one `snapshot` line, then one line per event.
2. The event vocabulary of DEC-304, which settles PRD-001's OQ-8: a `snapshot`
   line first; then events for windows, contexts, layout, focus, an init-file
   load, and stopping. Each event carries the facts of what it names, so a
   consumer need not keep state to read it, and each line carries a time
   (DEC-302). A subscriber may name the events it wants (DEC-299).
   `focus` says who has the keyboard: a window, a layer surface or the lock screen
   (DEC-300, DEC-305).
3. Events are a pure function of the old and the new state, except `stopping`,
   which the socket server writes (DEC-298). They describe
   settled state: a change undone within one manage sequence is not reported.
4. Title and app id changes reach the stream. Today they do not: the snapshot
   omits both (`window-facts-equal-p`, `src/model/restart-state.lisp`).
5. Each subscriber has a bounded queue. One that stops reading is dropped; it
   never delays the WM, request-reply clients or other subscribers.
6. Several subscribers at once, alongside request-reply. The server serves one
   connection at a time today (DEC-121).

## Non-Goals

- A subscribe mode for `bin/orrery`, or its replacement (IMP-156).
- Panopticon's orrery adapter, which is a slice in that repository.
- A Noctalia widget over the stream (IDE-026, IDE-032).
- Fullscreen, maximise and restore, and pads and pins shown or hidden: part of
  the vocabulary, delivered later (IMP-159).
- Events for input: key presses, pointer motion, commands run.
- Replaying events missed while disconnected. Reconnecting gives a snapshot.
- Compatibility with umbriel's protocol (QUE-002).

## Affected surface

- `src/model/`: the pure state-to-events function; the encoding beside
  `control.lisp`.
- `src/wm/restore.lisp`, `src/wm/wm.lisp`: the publish point.
- `src/wm/seat.lisp`, `src/river/river.lisp`: whether a layer surface has the keyboard.
- `src/session/control.lisp`, `src/session/subscribers.lisp` (new),
  `src/session/main.lisp`: subscriber connections, and their start and stop.
- `src/session/saver.lisp`: skipping a change to nothing saved.
- `src/packages.lisp`, `orrery.asd` and tests under `t/`.

## Risks, assumptions, open questions

- **OQ-1: WM lifecycle events. Resolved 2026-12-15 (user): cover both senses of
  reload.**
  - *orrery restarts under the same river session.* No subscriber is connected
    when orrery starts, so the `snapshot` line carries the start time and
    whether state was restored. A planned stop is an event, sent before the
    connection closes; after a crash the client sees only the disconnect.
  - *The init file is loaded again from the REPL.* An event, `config_loaded`,
    sent when the file is loaded through `load-init-file`. Evaluating single
    forms is not reported.
- **OQ-2: title and app id without rewriting the state file. Resolved
  2026-12-15 (user): extend the one snapshot.** Title, app id and the real
  keyboard focus join the snapshot `publish-state` compares, and the saver
  skips a change that touches nothing it saves. The file format is unchanged.
  DEC-196 expected this: a fact the feed needs "must be part of the snapshot".
- **OQ-3: frequent titles. Resolved (DEC-299):** every change is sent, as its
  own event; a subscriber may leave it out.
- **OQ-4: focus on a layer surface. Resolved (DEC-300):** no window, with a flag
  that says a layer surface has the keyboard.
- **OQ-5: focus while the session is locked. Resolved 2026-12-15 (user, DEC-305):**
  no window, with a flag of its own, so that locked time does not count as use of the
  last window.
- **Risk: after an unlock the stream can name a window that lacks the keyboard**
  (ISS-039). River clears the keyboard focus at an unlock, and orrery sends no focus
  because of one. Unless one was sent under the lock, `focus` names orrery's focused
  window until orrery next sends a focus. What orrery sends to river is outside this
  slice.
- **Risk: the publish point runs in manage's cleanup,** possibly after stack
  exhaustion. A subscriber there returns at once, does no I/O and does not exit
  nonlocally (QUE-010). Working out events must respect that, or run on another
  thread from the immutable snapshots.
- **Risk: shared state between threads.** REQ-027 lists it exhaustively, so a
  subscriber queue extends that list.
- **Assumption:** JSON lines, with keys and ids as in DEC-117.

## Summary

Done when:

- REQ-026's acceptance criteria hold, shown by an integration test in which a
  test subscriber records the events a scripted sequence of commands produces
  (PRD-001's verification basis).
- A stalled subscriber is dropped while window management and request-reply go
  on undisturbed.
- Each event in the settled vocabulary has a test of the pure function, except
  `stopping`, which a test of the server covers.
- A lock and an unlock each send a `focus` event, and while the session is locked
  `focus` names no window.
- A subscribe that fails, and a stop at any point, leave no subscriber behind once its
  thread has ended and the WM has run its next manage sequence.
- The gate is green, and so is the default-perturbation run (POL-001, POL-002).

## Follow-Ups

- IMP-156: a subscribe mode for the CLI.
- IMP-159: events for window states and for overlays shown or hidden.
- Panopticon: an orrery adapter.
