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
2. The event vocabulary, which settles PRD-001's OQ-8. Names are a sketch:

   | event | says |
   |---|---|
   | `snapshot` | contexts, windows and focus as they are now |
   | `focus` | the focused window (or null) and its context, together |
   | `window_opened`, `window_closed` | a window's facts |
   | `window_changed` | title, app id or attributes changed |
   | `window_attached`, `window_detached` | which context gained or lost it |
   | `context_opened`, `context_closed`, `context_renamed` | a context's facts |
   | `contexts_reordered` | the new sequence |
   | `layout_changed` | which context's tree changed |
   | `config_loaded`, `stopping` | WM lifecycle; a start is read from `snapshot` (OQ-1) |

   Each event carries the facts of what it names, so a consumer need not keep
   state to read it.
3. Events are a pure function of the old and the new state. They describe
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
- Events for input: key presses, pointer motion, commands run.
- Replaying events missed while disconnected. Reconnecting gives a snapshot.
- Compatibility with umbriel's protocol (QUE-002).

## Affected surface

- `src/model/`: the pure state-to-events function; the encoding beside
  `control.lisp`.
- `src/wm/restore.lisp`, `src/wm/wm.lisp`: the publish point.
- `src/session/control.lisp`, `src/session/main.lisp`: subscriber connections,
  and their start and stop.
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
- **OQ-3: frequent titles.** A terminal spinner changes its title several times
  a second. Send every change, coalesce, or let a subscriber choose events?
- **OQ-4: focus on a layer surface.** What `focus` says while a launcher has the
  keyboard. Panopticon records this as a known over-count under umbriel
  (its `docs/schema.md`).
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
- Each event in the settled vocabulary has a test of the pure function.
- The gate is green, and so is the default-perturbation run (POL-001, POL-002).

## Follow-Ups

- IMP-156: a subscribe mode for the CLI.
- Panopticon: an orrery adapter.
