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
2. A persisted form of the WM's state (DEC-193): per context its id, ordinal,
   name, new-window policy, `visited-p` and MRU place; each cell's tree and
   SL-016 floating list (leaves naming windows by identifier); per window its
   identifier, orrery id, floating box, attributes and the client's
   fullscreen and maximise requests (DEC-201); the primary seat's focus
   history. Encoded by a pure, versioned s-expression codec (DEC-194), whose
   encoder and decoder share one domain and its size and depth bounds.
3. A saver thread that writes that form atomically to
   `$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.state`, about 1 s after a
   change, and at stop (DEC-197, DEC-198). It writes only a text that
   decodes. Only `main` reads the file and runs the saver; a bare `start`
   neither restores nor saves (DEC-203).
4. Restoring at startup: decode and seed the minter at start; apply when
   `main`'s release, a mailbox item posted once the init file has loaded,
   runs (DEC-195, DEC-200); place each announced window by its identifier;
   prune unmatched leaves. WM-state edits made while held, by init forms or
   control-socket commands, are replaced by the restore; this is documented,
   not refused.
5. A publish point as each manage sequence ends, in every stop phase and
   whether or not a step failed, that hands subscribers the old and new
   immutable snapshot when it changed (DEC-196, DEC-204); nothing is
   published while a restore is pending (DEC-202). Persistence is its first
   subscriber; the state feed (IMP-008) subscribes later.
7. A mailbox drained one item at a time: an item that unwinds loses only
   itself, the items after it keep their order, and the drain asks for one
   more sequence when items remain. `main`'s one-shot release depends on
   it. A stop stranded by an unwind is out of scope (ISS-021).
6. Graceful degradation: a missing, unreadable or incompatible file, or one
   from another river session (by the identity of the socket the Wayland
   display names, links followed), means a fresh start, reported, never a
   failed startup (DEC-199). Any condition while reading, stack exhaustion
   included, counts as unreadable. An unreadable file, or one whose restore
   failed, is kept as `.bad` (DEC-202).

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

- `src/wm/wm.lisp`: window struct gains the identifier; `manage` gains the
  restore step, the hold on adoption, `drain` with its wakeup
  (`send-manage-dirty`), and `publish-state` as every sequence ends.
- `src/model/mailbox.lisp`: `drain` replaces `take-all` plus `run-contained`
  in `manage`.
- `src/river/river.lisp`: handle the `identifier` event.
- `src/wm/context.lisp`, `src/wm/cell.lisp`: building contexts and cells from
  restored state.
- `src/model/`: the codec and the one-slot handoff, pure (ADR-003); not
  shared with `control.lisp` (DEC-194). `attributes.lisp` gains a record
  check.
- `src/foreign/statx.lisp`: the `statx(2)` binding for the socket identity.
- `src/session/`: the saver thread; reading at start; `main` holds and
  releases the restore around the init file (DEC-200).
- `README.md`: drop "their layout is lost"; note that WM-state changes
  made while held (init forms, control-socket commands) are replaced by the
  restore, with the release as the boundary.
- `t/`: see design § Verification.

### Risks, assumptions, open questions

- **Q1 Codec sharing.** Settled: not shared (DEC-194).
- **Q8 Publish point.** Settled: DEC-196, amended by DEC-202 (no publish
  before the restore) and DEC-204 (every sequence publishes as it ends).
- **Q2 Write cadence.** Settled: about 1 s after a change, and at stop
  (DEC-197).
- **Q3 Thread.** Settled: a saver thread; the WM thread only hands off an
  immutable snapshot (DEC-197). REQ-027 and SPEC-001 § Concerns to be revised
  at reconcile to name the handoff as a shared object.
- **Q4 End of initial announcement.** Answered by research (river source):
  every surviving window is announced, with its identifier, in the first manage
  sequence after bind. See `research/research.md` § Cross-thread findings 1.
- **Q7 Session identity.** Settled: the Wayland socket file's identity
  (DEC-198).
- **Q5 Format versioning.** Settled: discard on mismatch; migrate only when
  a format change warrants it (DEC-194).
- **Q6 Spec coverage.** Resolved 2026-12-07 by REV-020: REQ-039 (PRD-001
  FR-023) is the requirement this slice implements; PRD-001 OQ-3 is answered
  in part.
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
  membership are as before. A restart into an empty context takes the
  keyboard from the hidden window.
- Integration, a separate orrery process: an edit reaches the file within a
  few seconds at the production delay, and survives a `SIGKILL`.
- POL-001 (zero warnings) and POL-002 (default-perturbation run green).

## Follow-Ups

- IMP-008: subscribe to this slice's publish point rather than build another.
- ISS-021: an unwind in a stop sequence strands river's stop (predates this
  slice; the drain's wakeup covers queued items only).

- IDE-014: surviving a whole-session restart; with IMP-033 and IDE-012 for
  where its orphans go.
- At reconcile: REQ-027 / SPEC-001 § Concerns name the publish handoff as a
  shared object (DEC-197); DEC-173's feed-seam consequence superseded by
  DEC-196; DEC-085 and DEC-090 notes (ids cross a process boundary; the file
  holds the id format too).
