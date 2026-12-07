# IMP-100: Round plan edges half-up so equal exact widths publish at most one pixel apart

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Context

`round-rect` (`src/model/geometry.lisp`) rounds each edge with CL `round`,
halves to even. That is not translation-invariant: two tiles of equal exact
width can publish two pixels apart. Found by RV-081 F-2 on SL-019's centred
master-stack: nested at origin 67½, exact side widths 51, 168, 51 publish as
50, 168, 52.

Rounding every edge as `floor(x + 1/2)` makes a published width depend only on
the exact width and the origin's fraction: it is always ⌊w⌋ or ⌈w⌉, so equal
exact widths publish at most one pixel apart, and the rects still partition.
`round-rect` is the one rounding the leaf step and `sendable-rect-p` share, so
the change is one function; tests pinning published pixels may move.

SL-019 states the two-pixel bound and does not change the rounding.
