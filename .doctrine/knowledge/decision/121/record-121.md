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
