# IMP-200: restore-last reaches the windows minimised in the pins or a shown pad

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`restore-last` reads the current context's cell only (`restorable-windows`,
`src/commands/minimise.lisp`). A window minimised in the pins or a pad is out of its
reach: only its bar, or `focus-window`, opens it. `minimise-tier` (IMP-199) makes this
easier to meet, since one key can minimise every pin.

Open: whether `restore-last` acts on the layer the keyboard is in, or on every shown one.
After `(minimise-tier :all)` on the pins the keyboard is back in the base, so the first
alone does not reach them.
