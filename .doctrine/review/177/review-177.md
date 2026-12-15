# Review RV-177 — design of SL-033

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

The second pass, asked for by the user because the repairs after RV-176 had no
independent reader. 2026-12-15, four pi `judgement` runs, each in a new session:

- Delivery, threads and river's lock and layer focus, with river's source at hand.
- A search for simpler mechanisms, and a cold read of the whole design.
- After the repairs: one on the new mechanisms, one cold read of the final text.

A fifth run read the last, small repairs (F-7 to F-9). The orchestrating Claude
session checked each claim against orrery's and river's source, set the
severities, and wrote the repairs. The kind-only argument in F-2 is its own.

Claims that held under attack:

- `session_locked` and `session_unlocked` are sent before the `manage_start` of
  their sequence (`WindowManager.zig`, `manageStart`).
- A thread started under the server's lock cannot leave the list before it is
  added: its exit takes the same lock.
- A stop during `call-in-wm`, and an overflow before the first take, end as the
  design says.
- SBCL 2.6.9, by experiment on a non-blocking Unix socket stream made as
  `connection-stream` makes it: a 1 s deadline ends a blocked write after 1.0 s,
  also when the client reads a little at a time; `close` with `:abort` returns at
  once with output buffered, and sends none of it; a shutdown from another thread
  ends a blocked write with a broken pipe.

Considered and not taken:

- The subscriber's thread owns the socket from the start and makes the call to the
  WM itself. A stop during the call still needs its own path, and DEC-303 gives the
  call to the accepting thread. With F-1's repair the gain is small.
- Removing closed subscribers at the start of `publish-state`: F-1's form needs no
  change there.
- Two reasons for a close and a flag, in place of three reasons: one slot more, and
  no path fewer.

Reviewer claims not raised:

- Between a lock request and `session_locked` nothing has the keyboard, and `focus`
  still names its last holder. True, for about 200 ms as a rule. DEC-305 speaks of the
  session being locked, and river says so only then.
- `contexts_reordered` might compare the snapshot's own order: the design defines
  sequence order under the table.
- The sequence diagram shows the first put without its condition: the wire section
  states the startup case.
