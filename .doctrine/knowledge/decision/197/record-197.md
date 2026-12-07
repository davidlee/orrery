# DEC-197: A saver thread takes the latest snapshot from a one-slot handoff, waits 1 s to coalesce, and writes atomically; stop writes what is left

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Amended 2026-12-07 by DEC-203: main reads the file, hands the decoded state to start, and runs the saver; bare start neither restores nor saves.


Note 2026-12-08 (SL-017 reconcile, REV-023; user reply "agreed"): the saver starts before the WM, and the WM is made with it subscribed; it still receives nothing until the WM runs and is stopped after it. The temporary file is made by `mkstemp`; a failed write is retried; a text is written only if it decodes. A SIGTERM is covered as far as the newest snapshot the saver holds when `main` unwinds; later publishes are lost.
