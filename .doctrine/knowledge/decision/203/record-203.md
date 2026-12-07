# DEC-203: main owns the restart state: it reads the file, hands the decoded state to start, and runs the saver; bare start neither restores nor saves

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


Note 2026-12-08 (SL-017 reconcile, REV-023; user reply "agreed"): a SIGTERM is covered as far as the newest snapshot the saver holds when `main` unwinds; later publishes are lost.
