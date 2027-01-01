# ISS-101: check-config passes a config that has a command which cannot work

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by SL-058 PHASE-17, which changed the arguments of `context-cell`.

A call with the wrong number of arguments gives a STYLE-WARNING when the config loads. `scripts/check-config` says "loads and
runs clean" and exits 0, so `just promote` does not warn of a config that needs a change.

Proposed repair: report the warnings of compiling the config's own files.
