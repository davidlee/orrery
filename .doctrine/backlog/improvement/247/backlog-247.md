# IMP-247: The feed carries the origin of a change, declared by the caller

From RFC-012. Events are the difference of two snapshots: they say what
changed, not who changed it. An agent that acts on the desktop and also
watches it sees its own acts as the user's, and can trigger itself.

Size: a small task (backlog, sketch, agree, implement). An earlier line
here said slice-sized; that was asserted from a count of open questions, not
from code, and the user's rulings below removed most of them (withdrawn
2026-12-26).

## The user's rulings, 2026-12-26

- Orrery carries the origin, and as much semantic detail as it reasonably
  can.
- **For now**, a caller on the socket declares its origin. No authentication
  or authorisation scheme: a caller that lies about this has too little
  motive and too little reach to justify one. A pragmatic ruling about the
  present, not standing governance.
- This does not settle whether access to the socket should be authenticated
  and partitioned. That stays open as RFC-012 question 2.

## What is known (a delegate's report; the merging was read in source)

- Nothing records origin today: not a transaction, a command entry, or an
  event.
- The cause is known where a change enters and lost before publication.
  Orrery publishes once per manage sequence, and one sequence can merge
  several requests and compositor events.
- Entry points, as a first vocabulary: the user (a bound key, button or
  wheel; a bar press; a drag); an application (opened, closed, retitled,
  asked for fullscreen or activation); a caller on the socket; orrery
  itself (restore, config load, a timer, a rule).

## Open

- Precision: a set of origins per publication, or one origin per event
  (a snapshot per unit, or tagging at the point of change). The user,
  2026-12-26: a low-ranking concern. Manage sequences that merge causes are
  expected to be rare enough that a simple policy such as "the user wins"
  will do. To settle later.
- What a caller declares, and where: per request or per connection; a free
  name, or a fixed set (user, agent, system) with a free label.
- The default for a caller that declares nothing.
- A picker the user drives arrives by the socket and is the user's act.
  RFC-010 charter 4.5 has the frontend pass the origin back; this should be
  the same mechanism, not a second one.
- Whether the command and its arguments travel with the origin (intent, in
  RFC-012's terms).

## Where it stands, 2026-12-26

Triaged. No sketch yet, no code. Next: read the entry points, bring a sketch
with the two decisions below, agree it, then build.

### What the rulings leave

One origin per publication, "the user wins" when a sequence merges several.
So the expected shape (an inference, not checked in code) is that of IMP-245,
built the same day:

- something notes the origins seen during one manage sequence, set where a
  change enters;
- a socket request may carry a declared origin;
- `publish-state` stamps the winner onto the snapshot, and events carry it.

### Decisions for the sketch

1. The vocabulary. Candidates: user, agent, application, system.
2. What a socket caller that declares nothing counts as. `bin/orrery` run
   from a key binding is the user's act and arrives by the socket; so does a
   picker the user drives (RFC-010 charter 4.5: one mechanism, not two).

### Terrain to ride (IMP-245, on main)

- `src/model/restart-state.lisp`: the snapshot's `lingers` slot, a fact
  `snapshot-equal` does not compare, and `snapshot-with`.
- `src/model/events.lisp`: `stamp-lingers` and its callers; `*event-table*`
  is where a field is added, and the tests check every event against it.
- `src/wm/restore.lisp` `publish-state`: the one place a snapshot is stamped.
- `t/events.lisp`, `t/fixtures/events.lisp`: adding a field to an event
  changes each written expectation of it (about 20 sites for `focus`).
- `t/layers.lisp` `*facade-exports*` and `scripts/perturb-defaults.lisp`:
  both must learn a new exported config variable.

### Entry points (a delegate's report; read them before relying on it)

- key, button, wheel: `src/river/river.lisp` to `press-work` and
  `run-target` in `src/wm/bindings.lisp`;
- socket: `answer` in `src/session/control.lisp`, `call-in-wm` in
  `src/session/session.lisp`, `perform-call` in `src/model/control.lisp`;
- compositor events write slots directly in `src/river/river.lisp`, not as
  commands;
- bar press, drag release, claim callback, workspace activation use
  `call-unit`.

### To check before the sketch

- Whether a spec or ADR-006 (a command is a transaction) governs the
  request format. SPEC-001 does not list the feed's fields.
- `origin` already has a meaning in RFC-010 charter 4.5 (seat, context,
  focused occurrence, project, run, captured when an interaction opens).
  Check the glossary and the exports before naming the field.

### Process notes from IMP-245

- Lint with an empty `XDG_CACHE_HOME`; a warm lint hid a warning (ISS-040).
- Run suites as `nix develop -c just test|integration|perturb NAME`.
- IMP-245's tests were written with the code, not red first. Do it red first.
- Other sessions share the working copy: commit by path.
