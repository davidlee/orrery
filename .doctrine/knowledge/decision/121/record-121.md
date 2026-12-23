# DEC-121: The control socket server: started by main, one accept thread serving one connection at a time, failing soft

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Amended 2026-12-06 (Codex pre-pass, user agreed)

- The connect probe is replaced by a lock: a refused connect does not prove a
  stale socket (a regular file also refuses), and unlinking on it could remove
  a file or another instance's endpoint.
- The parent directory rule covers an explicit ORRERY_SOCKET in a shared
  directory.
- The 5 s in call-in-wm bounds the wait to start, not the call; reply writes
  gained their own deadline so a client that stops reading cannot hold the
  one server thread.
- Unverified: which SBCL call gives flock (sb-posix or an alien call).


## Amended 2026-12-06 (review RV-047 F-1, F-3, F-5; user agreed)

These replace point 5 of the choice where they differ; SL-011's design § The
socket server is the full statement.

- Stale socket (F-1): the lock serialises cooperating starters; it is not
  evidence of staleness. An existing socket file is unlinked only when the
  lock is held and connect is refused. A connect that succeeds, or fails any
  other way, leaves the file untouched and the start fails.
- Path grammar (F-3): a socket path may contain only letters, digits and
  / . _ - + @; the server refuses to start on any other.
- Start rollback (F-5): each acquisition registers its release; a later
  failure runs them in reverse. The file is unlinked only after this server's
  own bind.
- Stop (F-5): admission ends first; the accept thread is woken and joined for
  at most 2 s. Settled: close, unlink, release the lock. Not settled (inside a
  started call): close the listener and the served connection, unlink, report;
  the thread keeps the lock until it ends.


## Amended 2026-12-06, second round (review RV-047 F-1, F-5 contests; user agreed)

Supersedes the stale-socket bullet of the amendment above.

- No connect probe: a refused connect does not prove staleness (a live process
  may have bound and not yet listened). Whoever binds PATH writes the file's
  device and inode into PATH.lock under the lock, and clears the record when it
  unlinks PATH at stop. A starter holding the lock unlinks an existing PATH
  only when its identity equals the record. Any other existing path is left
  for the user to remove, and the start fails naming it.
- Stop does not cancel a request already handed to call-in-wm. A pending call
  starts within the 5 s start timeout and runs, or is abandoned by it; stop
  reports a request in flight.


## Refined 2026-12-06, third round (review RV-047 F-1)

The ownership record is the file's device, inode and change time (ctime), read
after chmod. Device and inode alone can be reused by a replacement file after
the stale one is removed by hand. Same rule as agreed, with a stronger
identity.


## Amended 2026-12-06, fourth round (review RV-047 F-1; user chose option A)

Supersedes every earlier stale-socket rule in this record, including point 5
of the choice and the lock, probe and ownership-record amendments above.

- orrery never removes a file it finds at the socket path. Start binds; an
  existing path makes bind fail, the report names the file and the command
  that removes it, and the session runs without a socket.
- bind is the exclusive claim between concurrent starters. There is no lock
  file and no ownership record.
- After a crash the file stays and is removed by hand. scripts/session does
  not remove it: a second launch in a live session would delete a live socket.
- Stop unlinks the path only when its device and inode equal those recorded at
  this server's bind. Accepted residual: the gap between that check and the
  unlink, against a program that first deletes orrery's live socket.

Rejected: B, keep reclaiming on an ownership record and tolerate the race and
second-granularity ctime the review demonstrated.

Note 2026-12-06 (SL-011 reconcile, RV-059 F-3; user agreed to this note): point (10) is amended. Stop joins the accepting thread for the larger of 2 s and the read and write deadlines together (`join-bound`), so a client that costs only its deadlines is not reported in flight. With the shipped 1 s deadlines the bound is still 2 s.

Note 2026-12-06 (after SL-011 close; user: "I'd say so"): the open offer is answered yes. `scripts/session` should remove a stale socket left by a crash; IMP-082 carries it, including the hazard of a second launcher run in a live session.

Note 2026-12-16 (SL-033 reconcile, RV-199; user agreed): "one connection at a time" holds for request and reply only. An accepted `subscribe` is handed to a thread of its own, at most 16 at once, and the accepting thread goes on serving (DEC-303).


Note 2026-12-23 (SL-049 reconcile, RV-287 F-8; user agreed): the fourth round's "scripts/session does not remove it" is superseded by DEC-426. `scripts/session` removes a stale file before `main`: one that lstat shows is a socket of the user's own and whose non-blocking connect is refused. orrery's own start still never removes a file. Accepted residual: a second launcher for the same display and runtime directory could unlink a live orrery's socket between its bind and its listen; the init loop is serial, so only a manual launch can.
