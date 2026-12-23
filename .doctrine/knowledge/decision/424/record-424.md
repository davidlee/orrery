# DEC-424: A stop sequence does its stop work first; one bounded re-request per stop; the last resort ends what stays stranded

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

## Amended 2026-12-23 (DEC-430, DEC-431, user agreed)

(d)'s last resort is DEC-430's process exit under `main`, and only a waiting caller escalates (DEC-431). `leave-for-stop` sends `manage_dirty` before it sets `:leaving` (DEC-431).
