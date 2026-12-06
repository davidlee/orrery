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
