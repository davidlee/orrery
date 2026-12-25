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

## Built, 2026-12-26

The field is `actor`, not `origin`: the glossary (PRD-002) gives `origin` to a
chrome item's position, and RFC-010 charter 4.5 uses it for where an
interaction began. RFC-012 already defines an actor.

### The user's decisions, 2026-12-26

1. Vocabulary: `user` > `agent` > `application` > `system`, in that rank.
   What no actor claimed is the system's.
2. A socket caller that declares nothing is the user. `bin/orrery` sends
   `ORRERY_ACTOR` when set; when it is not and one of `CLAUDECODE`,
   `PI_CODING_AGENT`, `CODEX_VERSION` is, it sends `agent` (the user's
   addition).

### Shape

```
 unit site (:actor)  ─┐
 socket "actor" key  ─┼─► note-actor ─► wm-actors ─► winning-actor ─► snapshot-actor ─► "actor" on
 river.lisp handlers ─┘   (owned slot)  (emptied at     (pure, L1)     (publish-state)    each event line
                                         each publish)
```

- `*actors*`, `winning-actor`, `request-actor`, `change-actor`
  (`src/model/control.lisp`, `events.lisp`). A request's `actor` key is
  optional; a value outside the four is `malformed`.
- `call-unit` takes `:actor` and notes it inside the unit. `wm-actors` is an
  owned slot, so a failed unit takes its note back with no code of its own. A
  joined unit notes nothing.
- User sites: a press's two units (`bindings.lisp`), a press on chrome
  (`seat.lisp`), a drag's release (`drag.lisp`), a workspace activation
  (`workspaces.lisp`). A claim's callback and a posted item name no actor, so
  they are the system's.
- `call-in-wm` takes `:actor`, default `:user` (the REPL). The socket passes
  the request's; a subscription passes none.
- Ten handlers in `src/river/river.lisp` call `application-acted`.
- `actor` is an envelope field beside `ts` (`event-line`), not a row of
  `*event-table*`, so no per-event expectation changed. It is null on
  `snapshot` and `stopping`.
- Documented in `docs/control-socket.md` (§ Who did it), SPEC-001 § Wire, and
  the glossary. Both specs are drafts and were edited in place.

### Verified

Unit 33,395 checks, integration 2,014, `just perturb` (all), and a lint with an
empty `XDG_CACHE_HOME`: 0 warnings. The model, scope and publish tests were
red first. The test of `bin/orrery` was written after its code.

### Known gaps

- Config code that calls `call-in-wm` off the WM thread (`defkeymap` at
  load) counts as the user, by the default. RFC-012's table calls a config
  load the system's.
- No variable is set in the dev-envs jails; the three harness marks cover
  Claude Code, pi and Codex. Another agent needs `ORRERY_ACTOR=agent`.
- An output that comes or goes, and the lock, are the system's, with no note.
- Not built, and still open below: a free label naming which agent; intent
  (the command and its arguments on the event); one actor per event.
- Panopticon's adapter and other watchers do not read `actor` yet.

## Kept from triage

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
