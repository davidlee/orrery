# ISS-106: check-config can miss an init-file warning logged before the managing line

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found in ISS-094. `scripts/check-config` reports the init file's warnings (redefinitions of names already defined, ISS-019, and others)
from the "orrery: managing" line to the end of the log. On failure it prints the log from the same line. But `main` loads the init
file without waiting for that line, which the WM thread writes, so on a slow start a warning can come before it and is not reported.

The warnings are only reported and never make the check fail, so the cost is a missing note. The log cannot be read from its start
instead: loading orrery from source prints many redefinition warnings of its own.

Idea, not tried: start at a line that always comes before the init file, for example "restart state: ...", if `main` prints one on
every path; or wrap the user's init file in one that prints a line first, as the external tests do (`identity-init-file`).
