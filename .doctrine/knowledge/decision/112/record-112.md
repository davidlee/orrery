# DEC-112: Socket arguments are text parsed by the parameter's declared type; @id, digits and names designate; only the first tab-separated field is read

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Clarified 2026-12-06 (Codex pre-pass, user agreed)

Only designator types (context, window) read the first tab-separated field. A
string argument is taken whole. Parsing happens before the existing Lisp
command is called (Pi pass).
