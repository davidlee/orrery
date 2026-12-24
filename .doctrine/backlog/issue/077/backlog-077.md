# ISS-077: A resize press on a folded window's strip in a float takes an edge inside the float

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found in SL-054 PHASE-03.

In a float `(accordion () e c d)` with e open, a resize pressed on d's strip along
the bottom gets d's `:top` edge, owned by the accordion, from `grow-edges`, because
d is folded to no height. This was probed as a pure function; what the drag then
does was not followed.

On a folded container's strip the press moves the float's own edge (DEC-470).
SL-054's design leaves a window's strip to `hit-tile` on purpose.

To decide: should a window's strip in a float follow the container's rule?
