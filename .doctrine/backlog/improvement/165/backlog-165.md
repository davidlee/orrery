# IMP-165: layout_changed is silent when a config edit makes a tree's inner container its root

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`changed-containers` (`src/model/events.lisp`) lists a container of the new tree that is new or changed. When a tree's root is removed
and one of its inner containers, unchanged, becomes the root, nothing is listed, so `layout_changed` is not sent. The `tree` query is right.

No shipped edit does this: `normalise` keeps the root and `tree-unwrap` refuses it. A function given to `edit-tree` in a user's config can.

To report it, list the new root when its id is not the old root's. That adds a condition to the event, so SL-033's design (From two
snapshots to events, Changed containers) or its spec has to say so first. Found in RV-186, F-6.
