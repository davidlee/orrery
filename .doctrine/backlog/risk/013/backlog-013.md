# RSK-013: orrery started right after a killed one can be refused by river and exit

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by SL-017 PHASE-12's kill test (t/session-script.lisp,
`a-kill-recovers-recent-state`), once, under `just integration`.

Evidence: river frees a window manager's binding only when it handles the
dead client's hang-up (`~/.local/src/river/river/WindowManager.zig`, `bind`
answers `unavailable` while `wm.object` is set). That can lag the process's
death. A new orrery binding in that window gets `unavailable`; orrery warns
("river refused window management") and its WM ends
(`river-window-manager-v1-unavailable`, src/river/river.lisp).

Inference: a supervisor or script that restarts orrery within milliseconds
of a crash could see orrery exit at once. A restart by hand is far slower.
The test retries (`start-restored-once-river-lets-go`). Options if it ever
matters: `main` retries the bind for a short bound; or accept.

2026-12-30: the packaged session's supervisor (SL-057, DEC-512) retries such a start after 1 s,
and it counts toward the three failures that end the session. A checkout's init loop is
unchanged.
