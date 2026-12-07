# DEC-200: main holds the restore until the init file has loaded; while held, manage adopts no new windows

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Amended 2026-12-07 by DEC-203: main reads the file, hands the decoded state to start, and runs the saver; bare start neither restores nor saves.


Note 2026-12-08 (SL-017 reconcile, REV-023; user reply "agreed"): the restore applies on release, but not once a stop has been requested; the file is then left as it was.
