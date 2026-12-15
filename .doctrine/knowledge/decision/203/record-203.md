# DEC-203: main owns the restart state: it reads the file, hands the decoded state to start, and runs the saver; bare start neither restores nor saves

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


Note 2026-12-08 (SL-017 reconcile, REV-023; user reply "agreed"): a SIGTERM is covered as far as the newest snapshot the saver holds when `main` unwinds; later publishes are lost.


Note 2026-12-15 (CHR-038, drift found while authoring SPEC-004): the choice says `main` starts the saver after the WM. DEC-197's note of 2026-12-08 (REV-023, user reply "agreed") rules otherwise, and the code follows it: `start-restored` starts the saver before the WM, so the WM is made with it subscribed and a failed restore can mark the file. The saver is still stopped after the WM thread ends.
