# DEC-199: Every bad restart-state case is reported once and becomes a fresh or partial start; restore commits all at once; a bad file is left for the next write

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Amended 2026-12-07 by DEC-202: nothing is published while a restore is pending; an unreadable file or one whose restore failed is renamed aside to .bad.


Note 2026-12-08 (SL-017 reconcile, REV-023; user reply "agreed"): a file over the size bound, and any `restart-state-fault` while reading (every serious condition but an SBCL interrupt), are unreadable files. An interrupt during the read or the restore build condemns nothing: the read ends the start and keeps the file unmarked; the build leaves the restore unsettled and the file kept (RV-085 F-4).
