# DEC-285: SL-030 keeps pads through a restart but not which pad is shown; the slot and flag persist in SL-032

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->



Amended 2026-12-14 (user agreed; Codex review relayed by the user): restore also passes the pads to built-focus, so pad focus history survives (restore.lisp:174 gave it only the sequence and the pin).