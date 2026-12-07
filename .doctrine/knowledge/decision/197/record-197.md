# DEC-197: A saver thread takes the latest snapshot from a one-slot handoff, waits 1 s to coalesce, and writes atomically; stop writes what is left

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Amended 2026-12-07 by DEC-203: main reads the file, hands the decoded state to start, and runs the saver; bare start neither restores nor saves.