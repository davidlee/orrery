# ISS-044: tree-group duplicates windows when its members include a container and that container's own descendant

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by Codex at SL-034's checkpoint (RV-202 F-3), by a probe of the model API.

With `run-h[A, G[B, C]]`, where `G` is a `share-v`, `(tree-group tree A (A G B) 'tabbed)`
gives a tree that holds `B` twice, once inside `G` and once beside it. `G` also enters the
group as a fresh child, so it loses its width.

Cause: `B` is not a sibling of `A`, so it is removed first. That rebuilds `G`, and the member
list still names the old `G`.

No command can ask for this today. `group` does nothing for a container that holds the
selection, and a selected run is made of siblings. Only a caller of the exported function
can, such as code in the user's config.

`tree-group` already refuses members without the incumbent, or with a repeat. Refusing
members of which one holds another belongs beside that check.

## Fix (agreed and built 2026-12-28)

`tree-group` signals an error when one member lies inside another, beside its check for a
repeated member. Grouping a container with the one that holds it, the inner one as incumbent,
used to end in an unrelated type error; it is refused the same way. Test:
`tree-group-signals-an-error-for-a-member-inside-another` (`t/tree.lisp`).
