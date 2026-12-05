# IMP-031: Reserve space for a status or panel bar (layer-shell exclusive zones or an orrery panel)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Note (2026-12-05, from IMP-039): the layer-shell global is now bound
(`wm-layer-shell`). Remaining: per-output `river_layer_shell_output_v1`
for `non_exclusive_area`, and `set_default` (river currently logs
"window manager did not set default layer surface output, choosing
arbitrary output").

Implemented (2026-12-05, no slice; sketch agreed in session; jj workspace
`.worktrees/bar-reserve`, change `mnvswrkk`): one
`river_layer_shell_output_v1` per output (`reconcile-layer-outputs`, in
`manage` after `reconcile-layer-seats`); `non_exclusive_area` stored on the
output; `wm-area` prefers it over the whole output; `set_default` follows the
laid-out output (ends river's "did not set default layer surface output"
log); the output-removed handler destroys the layer output before the output.
Tests: t/layer-shell.lisp (5 new). Gate 3372/0, lint 0, integration 437/0,
perturbation pass.

Bar toggle needs no orrery code: `noctalia msg bar-toggle` releases the
bar's exclusive zone, and river's next non_exclusive_area relays out. The
user added the binding to the default binds.

Checked live (2026-12-05, user, nested river with noctalia): windows start
below the bar; Super+b hides it and windows take the space; a second
Super+b brings it back. REQ-019's criterion holds. The bind is the
`toggle-bar` command (commit qrrtvqtp); a lambda in `defkeymap` fails
macroexpansion.
