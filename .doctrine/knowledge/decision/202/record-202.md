# DEC-202: Nothing is published while a restore is pending; an unreadable file or one whose restore failed is renamed aside

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


Note 2026-12-08 (SL-017 reconcile, REV-023; user reply "agreed"): `main` always holds, so publishing starts at the release. A kept file is hard-linked to `.bad`, so the path is never absent. The restore outcome reaches the session layer through `on-restore-failed`, which sets the saver mark before the pending slot is cleared, so before any publish.
