# DEC-199: Every bad restart-state case is reported once and becomes a fresh or partial start; restore commits all at once; a bad file is left for the next write

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Amended 2026-12-07 by DEC-202: nothing is published while a restore is pending; an unreadable file or one whose restore failed is renamed aside to .bad.