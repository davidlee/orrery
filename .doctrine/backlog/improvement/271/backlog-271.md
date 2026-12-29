# IMP-271: On a river without activation or workspaces, orrery says once what is missing, as it does for wheels

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

REQ-045 (orrery runs on mainline river) asks that a fork-only feature reports, once,
that it is unavailable and why. SL-057 did that for wheel bindings
(`name-unbound-wheels`, `src/wm/bindings.lisp`). Two more globals can be missing, and
their absence is silent:

- `river_activation_manager_v1`: no window is recognised by its activation token, so a
  window opened by a program that was already running can miss its context.
- `river_workspace_manager_v1`: the bar is given no contexts.

README, "What stock river lacks", documents both. One line for each at connection
would complete the requirement's second criterion.

Raised by RV-320 F-5 (`doctrine review show RV-320 -f F-5`).
