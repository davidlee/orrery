# IMP-079: Wrapping sibling swap

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found in the navigation survey (2026-12-06). `tree-swap` exchanges a window
with its `:next` or `:previous` sibling, each keeping its weight, and stops at
the end of the container: "there is no wrap" (`src/model/tree.lisp`). Moving a
child from last place to first therefore takes N presses, and the `tabbed`
container's tab order cannot be cycled.

`swap-position` resolves the partner through `neighbour`, which takes a `:wrap`
keyword; `tree-swap` does not pass it. The change is one keyword threaded
through `swap-position` and `tree-swap`, plus a docstring and a test. It also
clears a wart: `tree-promote` reaches first place by swapping with the second
child when it is already first, so promoting twice toggles the top two — with a
wrap, `:first` suffices.

Whether it belongs in SL-014 or stands alone is a design question: the slice
already touches sibling order (`rotate`, `mirror`), so it is likely to be
absorbed there.

Related: SL-014, REQ-014.
