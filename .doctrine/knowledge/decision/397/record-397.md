# DEC-397: A send checks the whole selection before anything moves, and its warning names the moved entry

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Amended 2026-12-21 (SL-045 inq-10, review by orrery.61; user 'yes'): float first only when some window will arrive. When the destination already holds every window of the selection the send detaches directly, as the one-window send-float-first-p does, and needs no box; 'no box liftable' refuses only a send that floats first.