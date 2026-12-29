# ISS-089: orrery NAME --json: an option after the name gives jq's usage and an internal error

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`orrery windows --json` prints jq's usage ("Unknown option --json"), then `internal: The value 0
is not of type (INTEGER 1)`, status 1. bin/orrery passes the arguments to jq as `--args`, which still
reads an option among them, so the request is empty; and the server answers an empty request with an
internal error, not bad-arguments. Two faults: any argument that starts with `--` (a context name,
say), and the empty request. The right form is `orrery --json windows`.

Seen in SL-057's PHASE-12, orrery 0.1.0, jq 1.8.2.
