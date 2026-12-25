# IMP-247: The feed carries the origin of a change, declared by the caller

From RFC-012. Events are the difference of two snapshots: they say what
changed, not who changed it. An agent that acts on the desktop and also
watches it sees its own acts as the user's, and can trigger itself.

Slice-sized. Not a small task.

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
