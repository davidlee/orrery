# DEC-048: SL-005 verification: pure tests and properties, painter pixel tests, one headless survival test, one human look; no test depends on the default style

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


Note 2026-12-04 (Codex review of the inquiry, accepted): the headless test needs a positive witness, since a session that survives with no chrome would pass. It must see a chrome commit on the real river connection, inject one preparation failure, and see a later successful update; suppressing chrome emission must fail it.