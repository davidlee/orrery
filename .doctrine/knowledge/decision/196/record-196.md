# DEC-196: One publish point at the end of each manage hands subscribers the old and new immutable state snapshot, only when it changed

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Amended 2026-12-07 by DEC-202: nothing is published while a restore is pending; an unreadable file or one whose restore failed is renamed aside to .bad.