# DEC-427: The river init restarts noctalia after every 'orrery: managing' line

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

## Amended 2026-12-23 (DEC-432, user agreed)

The watcher follows DEC-432: the ready line is printed when river answers a sync after the binds, under `main` only; one watcher, started once, follows `session.log` from a recorded offset with `tail -F --pid=$$`, owns noctalia by pid, and runs `kill; wait` before each restart.
