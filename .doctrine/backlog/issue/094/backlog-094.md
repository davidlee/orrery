# ISS-094: a-stop-from-the-init-file-leaves-startup-incomplete can fail on a loaded machine

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Seen once by SL-058 PHASE-08, with the machine's load at 24, and in none of seven other runs. No source or test of it
changed in that phase.

The session exits 0, but its log lacks "orrery: managing". Inference from the test's order of events: the init file's
stop can come before the manager's first line. STD-004 asks a test to wait for an event.
