# IMP-060: window-by-id lookup for the feed and control interface

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Follow-up named by SL-009's design (§ Decisions and open questions). Windows
carry a minted id (DEC-092), but no lookup exists: DEC-086 defers
`window-by-id` to its first consumer, the id-shaped feed (IMP-008) or the
control interface (QUE-002). Build it with that consumer, not before.
