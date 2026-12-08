# CPT-003: Rule: a pure function placing a container's children

A *rule* is a pure function that places one container's children (ADR-004 §2):

```
rule : (children params rect active) -> one placement (rect, visible-p) per child
```

Rules work in exact rationals; `active` is the container's active child.

Built-in rules: `share-h`, `share-v` (weights normalised to fill the rect),
`overlay` (every child gets the rect, the active one visible),
`master-stack`. Not yet built: `run` (h or v; weights are lengths in
fractions of the viewport, offset by a camera), `grid`.

A rule is named by a symbol, so redefining it at the REPL changes the
running layout (ADR-004). Changing the layout sets one container's rule and
keeps its children, so it is lossless.

Optional traits, declared on the rule symbol and read by generic operations:

- *axis*: `:horizontal`, `:vertical` or nil; used by directional move and by
  resize;
- *transparent-p*: whether a one-child container looks the same as the child
  alone, so it collapses (`share-h`, `share-v` and `master-stack` yes,
  `overlay` no);
- *move-edge*: the edge-move handler. The default trades weight with the
  sibling on the rule's axis; `master-stack` moves its `:ratio` divider;
  `overlay` ignores edge moves.

## Note (2026-12-08, SL-019 reconcile, REV-024; user reply "approved")

Traits gain `mirror`: the container mirrored, by default its children reversed (DEC-209). `master-stack` now has three columns (left stack, master, right stack); `:left-max` caps the left one, and its edge handler moves the `:ratio` divider over the columns, both dividers at once when centred.


## Note (2026-12-08, SL-020 reconcile, REV-025; user reply "agreed")

`run-h` is built: a root-only rule placing columns of one fixed width (`:width`) on a strip a camera shows (DEC-217, DEC-218). `run-v` and `grid` are not yet built. Traits gain `root-only-p`: the rule may sit only at a cell's root (DEC-222).
