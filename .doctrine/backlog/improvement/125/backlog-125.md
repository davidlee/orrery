# IMP-125: Property: no operation signals for any generated tree and subject, containers included

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-09 from RFC-004 T7 (the test strategy's next increment), which
closed on this item among others. Ranked above IMP-126.

## Why

ISS-029's fix (2026-12-09) passed its tests and left a crash: `tree-move` on a
container holding every window called `normalise` on a nil from `wrap-root`.
The tests covered the cases the brief listed. No property would have caught
it:

- No property says an operation returns without signalling for any generated
  tree and any subject.
- The move generator's subject is always a window: `random-move` picks one by
  index (`t/properties.lisp:184`). A selected container is never moved.

## Sketch (not agreed)

- One property over the generated edit sequences: each tree operation, applied
  to any tree with any subject the commands can name (a window, a container, a
  window that is absent), returns a tree or a stop and does not signal.
- The subject generator gains containers and the absent window. That is a
  generator-reach change, so it wants its reach test beside it, as the other
  generators have.
- The operations: `tree-move`, `tree-move-edge`, `tree-group`, the unwrap, the
  swaps, `tree-insert`. Extend when one is added.
- A deliberate `error` for a caller bug (`direction.lisp:223-225`,
  `tree.lisp:567-571`) is not a failure of this property; the property must
  say which conditions it allows.
