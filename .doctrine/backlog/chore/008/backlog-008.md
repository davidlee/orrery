# CHR-008: Rename entry-anchor: 'anchor' is a group's anchor (PRD-002)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

PRD-002 (the glossary) defines *anchor* as the member of a group whose
place the group takes (`src/model/tree.lisp`, SL-004). `entry-anchor`
(`src/model/direction.lisp`) uses the word for something else: the child
a newcomer lands after. Rename it, e.g. to `entry-predecessor`.

Do this with or after CHR-006, which may fold `entry-anchor`'s
`:after-recent` branch into a shared function with `active-child`.
