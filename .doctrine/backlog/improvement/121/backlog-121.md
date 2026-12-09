# IMP-121: Unwrap the selected container: its children take its place

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Asked for by the user on 2026-12-09, while trying IMP-120's prototype live:
pushing windows out of a master-stack and moving them about can leave
"interesting" states, such as a master-stack nested in a master-stack. The
user wants to outline a container and unwrap its contents.

**Nothing does this today** (checked: no ungroup, unwrap, flatten or splice in
`src/commands/commands.lisp` or `src/model/tree.lisp`; no backlog item). The
inverse, `group`, exists. The pieces are there: container selection
(`select-parent`, SL-008), and edits through the selection that keep it
(DEC-073).

**Sketch, not agreed:** a pure `tree-unwrap (tree container)`: the container's
children take its place in its parent, in order; the root is refused, since it
has no parent. A command `unwrap` acting on the selected container.

Open: what weights the children take in the parent (their own, or a share of
the container's); where the selection lands afterwards.

The same trial says this matters more as structure becomes easier to create by
accident, and that it leans on being able to *see* the structure (IDE-009).
