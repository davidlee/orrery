# DEC-313: A group takes the width of the column it replaces

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Note 2026-12-16 (SL-034 reconcile, RV-207 F-2; user's ruling): wrapping a share root that holds two columns leaves one child in the old root, which then collapses. That column takes the nil width of the outer child (DEC-307), so it loses its own. This stays as it is.
