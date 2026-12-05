# IMP-059: Minter can admit ids read from outside the session (restore, external commands)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Follow-up named by SL-009's design (§ Decisions and open questions). The
minter's issued set only grows and holds only ids it minted (DEC-085). Restore
(IMP-004 and persistence) and external commands (QUE-002) bring ids from outside
the session; without an operation to admit them, a later mint can collide with
a restored id. Needed by the first consumer that reads ids back in.
