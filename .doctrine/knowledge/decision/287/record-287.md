# DEC-287: A pad's spawn is a one-shot window claim admitting the matching window straight into the pad as a float

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->



Note 2026-12-14 (ASM-006 evidence): the default match predicate treats a null app-id as no app-id (it never matches), distinct from the empty string. If phase 1 finds a pad launcher that sets its app-id after its first commit, the fallback is to re-match pending claims when an app-id arrives (river delivers it in a later manage sequence); that window will already have appeared in the workspace, so the same-pass no-flash guarantee covers adoption-time matches only.