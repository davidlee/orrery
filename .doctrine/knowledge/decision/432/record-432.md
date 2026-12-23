# DEC-432: orrery: managing means river processed this instance's binds; one watcher, tied to init, owns noctalia

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Amended 2026-12-23 (SL-049 reconcile, RV-287 F-5; user agreed)

(2): the shell can reap an exited child before `wait`, so the recorded pid alone does not prove ownership. The watcher signals the pid only while `/proc/PID/comm` is noctalia's (`noctalia`, or `.noctalia-wrapp` after the nixpkgs wrapper's exec). Accepted residue: a reused pid that is another noctalia.
