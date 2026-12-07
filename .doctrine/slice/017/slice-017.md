# Survive an orrery restart: contexts, trees and membership restored under the same river session

## Context

Today every restart of orrery loses every context, name, layout tree and
membership. Most restarts are of orrery alone: a crash, an upgrade, or the
development loop. river keeps running through them and keeps its windows.
That makes the loss a daily cost. On 2026-12-07 the user moved this case,
and only this case, from post-v1 into v1. A restart of the whole session stays
post-v1 under IDE-014.

Evidence gathered while sizing IDE-014 (see its § Sizing):

- river's `river_window_v1.identifier` event (protocol v4+) is unique and never
  reused. It survives the WM client going away: river keeps the window and its
  foreign-toplevel handle, and the next WM client gets the same identifier.
- orrery does not record the identifier today.
- No serialisation of contexts or trees exists. `src/model/control.lisp`
  encodes socket replies only.
- The minter can be seeded with the ids read back (IMP-059, done).

## Scope & Objectives

When orrery restarts and river runs on, orrery comes back as it was:

```
orrery stops ──► river keeps its windows ──► orrery starts
                                               │ reads the state it wrote
                                               │ river re-announces each window
                                               ▼   with the same identifier
                               contexts, names, MRU order, trees, membership
```

The state belongs to one river session. A file left by an earlier session is
not restored from.

In scope:

1. A window carries river's `identifier`.
2. A persisted form of the WM's contexts: id, ordinal, name, new-window
   policy, MRU order, and each context's cell tree (containers with rules and
   params; leaves naming windows by identifier). It covers whatever SL-016
   (floating) has added to the cell by then.
3. Writing that form atomically, in a place scoped to the river session
   (likely `$XDG_RUNTIME_DIR`, beside the control socket of QUE-002). Cadence
   is a design decision.
4. Restoring at startup: build contexts and trees before the first manage
   sequence; place each announced window by its identifier; prune leaves still
   unmatched once river's initial announcements are over; seed the minter with
   every id read.
5. A publish point: one place in the WM loop, after state settles, that tells
   in-process subscribers the state changed. Persistence is its first
   subscriber; the state feed (IMP-008) subscribes later, so the mechanism must
   leave room for the feed to learn *what* changed (decided 2026-12-07:
   persistence first, one publish point for both).
6. Graceful degradation: a missing, unreadable or incompatible file, or one
   from another river session, means a fresh start, reported, never a failed
   startup.

## Non-Goals

- A restart of the whole session (river and clients). Contexts surviving it,
  and windows rejoining by rule, stay with IDE-014, post-v1.
- Matching a window that a client closed and reopened. It gets a new
  identifier; no key can match it. It is an orphan.
- Rejoining orphans by rule (IMP-033) or into a landing context (IDE-012).
  Those decide where orphans go; this slice only produces them.
- Relaunching clients, or any session manager behaviour.
- Persisting keymaps, modes, configuration or any state that init code
  already rebuilds.
- Undo history or a log of past states.

## Summary

### Affected surface

- `src/wm/wm.lisp`: window struct gains the identifier; WM construction takes
  the restored state.
- `src/river/river.lisp`: handle the `identifier` event.
- `src/wm/context.lisp`, `src/wm/cell.lisp`: building contexts and cells from
  restored state.
- `src/model/`: the codec, as pure functions over trees and contexts
  (ADR-003), perhaps shared with `control.lisp`.
- `src/session/`: reading at start, writing during the run and at stop.
- `t/`: unit tests for the codec and the matching; one integration test for
  an orrery restart under a running river.

### Risks, assumptions, open questions

- **Q1 Codec sharing.** Leaning (2026-12-07): no. The socket queries and
  the feed are a lossy public view under a compatibility promise; the
  persisted form is lossless and private. Sharing would tie the socket's
  promises to the internal tree shape. At most, small field encoders are
  shared. To be settled in design.
- **Q8 Publish point.** Where in the WM loop does state count as settled
  (end of a manage or render sequence)? How do subscribers register? What
  must it carry so IMP-008 can derive events later? Read IMP-008 in design.
- **Q2 Write cadence.** Every change (debounced), or only at stop? Stop-only
  loses everything on a crash, which is one of the main cases.
- **Q3 Thread.** ADR-002 makes the WM thread the owner of state. Encode on the
  WM thread and write elsewhere, or write on the WM thread?
- **Q4 End of initial announcement.** When may unmatched leaves be pruned?
  Assumed: after the first manage sequence following bind, river has announced
  every existing window. To be confirmed against river's source.
- **Q7 Session identity.** How does orrery tell that a file came from this
  river session? Matching identifiers alone is not enough: a session with only
  named empty contexts has no window to match. Candidates: river's PID and
  start time, or a token in the runtime directory.
- **Q5 Format versioning.** The tree shape is still moving. Version the file
  and discard on mismatch, or migrate?
- **Q6 Spec coverage.** PRD-001 OQ-3 (context persistence) is open, and no
  requirement covers persistence. This slice needs a PRD revision: a
  requirement for surviving an orrery restart, and a partial answer to OQ-3
  (yes within a river session; across sessions, post-v1).
- **A1** river is built with protocol v4 or later wherever orrery runs.
- **R1** SL-016 changes the cell (floating boxes). Sequenced after SL-016 so
  the codec covers its final shape.

### Verification / closure intent

- Unit: the codec round-trips every tree shape and context field; matching
  places known identifiers, prunes unknown leaves, seeds the minter.
- Unit: every degraded file case, and a file from another session, starts
  fresh.
- Integration: under one river, start orrery, build named contexts with
  layouts, stop it, start it again; contexts, names, order, trees and
  membership are as before.
- POL-001 (zero warnings) and POL-002 (default-perturbation run green).

## Follow-Ups

- IMP-008: subscribe to this slice's publish point rather than build another.

- IDE-014: surviving a whole-session restart; with IMP-033 and IDE-012 for
  where its orphans go.
- PRD-001 revision for OQ-3 (Q6).
