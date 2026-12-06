# IMP-069: Children carry arbitrary metadata: one copying constructor for the occurrence record

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

The user wants a `child` (a window's or container's membership in one cell's
tree, `src/model/tree.lisp:32`) to carry arbitrary metadata. RFC-001
recommendation 1 and DEC-100 already make the child the occurrence record.

Prerequisite, found by SL-013's research (`research.md` R-1, X-3): five sites
rebuild a child field by field (`reitem`, `tree-set-weight`,
`child-plus-weight`, `fresh-child`, `group-children`), so any slot added to
`child` is silently dropped on resize, collapse, regroup and re-entry. One
constructor that copies a child with changes, used everywhere, fixes that and
is the seam for metadata.

Open: what metadata survives a child leaving its container (`fresh-child`'s
reset point), and whether metadata is typed slots or an open property list.

SL-013 needs the copying constructor for its mode mark and may land that half.
