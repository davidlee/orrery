# CHR-006: One definition of the most recently focused child: entry-anchor and active-child

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by the SL-004 PHASE-03 review (F-6). `entry-anchor`'s `:after-recent`
branch (`src/model/direction.lisp`) repeats `active-child`'s body
(`src/model/plan.lisp`): `history-positions`, then `most-recent-child`, falling
back to the first child. plan.lisp was frozen during SL-004 (PHASE-08 VA-3), so
the duplication was tolerated. Keep one definition, e.g. `active-child`
delegating to a children-level function both use.
