# IMP-008: State-change feed for external programs

Deliver REQ-026: external programs subscribe to WM state changes, so a bar
(noctalia, waybar) shows current state and a script collects usage metrics
and event histograms.

Wanted before orrery is the daily WM: the author collects these metrics
from umbriel's IPC today, and PRD-001 §5 lists it as an acceptance gate.

Blocked on the form of the external interface (QUE-002), which the feed
shares with queries and actions (REQ-020). PRD-001's OQ-8 holds the event
vocabulary; the umbriel metrics scripts are the reference consumer.

## Known client work: the subscriber replaces the client

This item carries the control client's replacement, decided during SL-015's
design run (2026-12-06) rather than left to a trigger.

- `bin/orrery` is one-shot request-reply: a request line in, one reply line
  out, both under a read deadline (DEC-119, DEC-121). A subscriber needs the
opposite: a long-lived connection, a stream of lines, reconnection, and an
exit-code and lifecycle story the contract has no room for. That is DEC-119's
"a feature that needs more replaces the client; it is not extended".
- So the replacement serves two modes: **request-reply** and **subscribe**.
- The request-reply mode keeps argument pass-through exactly (P): positional
  arguments forwarded verbatim, no per-command knowledge, no flags. Replacing
  the language must never change how a user invokes a command — the shell's
  spelling is the canonical form, and sugar, if ever wanted, is an addition
  over it.
- SL-015 (window extension attributes) ships its invocation on the current
  client and expects no rework from this replacement, because that invocation
  is already the pass-through form.
- DEC-119's candidate order stands: Zig, Rust, Janet or similar before C; a
  saved SBCL core also possible. Latency and binary size are unmeasured and
  are measured at implementation.

## Publish point comes from SL-017 (2026-12-07)

Decided with the user: SL-017 (survive an orrery restart) lands first and
builds one publish point in the WM loop — a signal, after state settles, that
state changed. Persistence is its first subscriber; this feed subscribes to it
rather than building its own. SL-017's design reads this item so the mechanism
leaves room for the feed to learn what changed. The encodings stay separate:
the feed is a public, lossy view; the persisted form is private and lossless.

## Reconciled 2026-12-08 (SL-017, REV-023)

The publish point exists: `add-state-subscriber` / `remove-state-subscriber` in `src/wm/restore.lisp`, or `start :subscribers`. The feed subscribes to `publish-state` and builds no seam of its own. Subscriber contract: SPEC-001 § Manage sequence, including no nonlocal exit (QUE-010).

## Scoped as SL-033 (2026-12-15, user: "yep sounds good")

- **Events, not repeated query results.** The stream opens with a snapshot,
  then sends one event per change, worked out from the publish point's old and
  new state. This departs from the umbriel form in QUE-002 § Settling.
- **Added by the user:** context reordering, and WM lifecycle (start, reload).
- **The client is split out** to IMP-156, which supersedes "Known client work"
  above: whether to replace the shell client is reviewed there, not assumed.
- **Correction to "Reconciled 2026-12-08":** subscribing to `publish-state` as
  it stands is not enough. It compares restart state, which omits title and app
  id, so a title change is not published. SL-033's OQ-2 settles this.
- Panopticon gets an orrery adapter in its own repository.
