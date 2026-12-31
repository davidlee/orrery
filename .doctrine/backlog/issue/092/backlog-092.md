# ISS-092: Moving a container that also holds an embed makes a restart file that orrery refuses

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by SL-058 PHASE-08; it predates that slice, and one display is enough.

`move-items-to-cell` leaves the embed behind in a container with the same id as the one that moved, so the id is live in
two cells. The next start answers `the id "22k" appears twice` and restores nothing: the whole saved layout is lost.

To reproduce: context "a" holds `(share-h y (tabbed z v <embed of b>))`; select the tabbed container;
`move-to-context "c"`; restart.

Proposed repair: what enters the other cell has no id when a part stays behind (`without-ids`,
`src/model/displacement.lisp`). Best done before SL-058 PHASE-10, which replaces the file format.
