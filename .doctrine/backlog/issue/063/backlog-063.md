# ISS-063: Master-stack ignores the master's own weight, so grouping the master with a stack window can build up weight unseen

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Left over from ISS-062. `master-stack` sizes the master by `:ratio` and ignores
its weight (`src/model/builtin-rules.lisp`, `master-stack`), but uses the stack
children's weights, so it is not a `weightless-p` rule. Grouping the master with
a stack window sums both weights. The sum shows only when that child later
becomes a stack child. Found by reading; not reproduced.
