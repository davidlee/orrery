# ISS-090: A successful project load at startup shows a popup

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Reported by the user, 2026-12-31: a restart shows "22 active projects, generation 1".

`take-outcome` (`src/session/projects.lisp`) put every load's outcome on screen but
`no-file`. Fixed: the load at startup is shown only when it fails. A reload the user
asks for is shown either way. Every outcome is still said on stderr and answered by
`project-registry-status`.
