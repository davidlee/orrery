# CPT-003: Rule: a pure function placing a node's children

A *rule* is a pure function that places one node's children (ADR-004 §2):

```
rule : (children, params, rect) -> one (rect, visibility) per child
```

Built-in rules: `share` (h or v; weights normalised to fill the rect),
`overlay` (every child gets the rect, one visible), `run` (h or v; weights
are lengths in fractions of the viewport, offset by a camera),
`master-stack`, `grid`.

A rule is named by a symbol, so redefining it at the REPL changes the
running layout (ADR-004). Changing the layout sets one node's rule and keeps
its children, so it is lossless.

Optional metadata, read by generic operations:

- *axis*: h, v or none; used by directional move and by resize;
- *single-child transparency*: whether a one-child node looks the same as
  the child alone (`share` and `master-stack` yes, `overlay` no);
- *resize handler*: for rules whose size is a parameter, such as a master
  ratio, rather than sibling weights.
