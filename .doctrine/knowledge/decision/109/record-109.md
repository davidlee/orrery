# DEC-109: Control socket wire: cmd names the command or query directly; replies are ok or a named err

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Note 2026-12-16 (SL-033 reconcile, RV-199; user agreed): `subscribe` exists (SL-033). Its stream has no `ok` reply: the first line is the snapshot. It adds two error names, `unknown-event` and `too-many-subscribers`. `docs/control-socket.md` has the account.
