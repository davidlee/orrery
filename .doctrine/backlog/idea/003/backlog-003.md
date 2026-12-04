# IDE-003: Panes: containers with a capacity; master layouts as composed trees instead of positional rules

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the SL-004 design inquiry (user, 2026-12-04), while settling
`master-stack`'s directional moves.

Observation: a master layout looks like a composed tree,

```
root: share-h
 ├─ M   master pane: any rule (share-*, overlay), capacity 1..n
 └─ S   stack: share-v
```

where a *capacity* on M decides what a window entering it does: join (below
capacity) or displace an occupant (at capacity; a cross-container swap,
IMP-028). This would give, without growing the `master-stack` rule: more than
one master window, a master pane with its own rule, and the divider as plain
weights under generic resize. Centred master is the same with two stacks.

What the flat `master-stack` rule gives that this tree does not, today:

- The master slot is always filled: closing the master makes the next window
  master, because the slot is derived from order. In the tree, an emptied M is
  pruned by `normalise` and nothing is promoted. ADR-004 §2 chose rules on a
  flat container for algorithmic layouts so that no repair logic is needed.
- A pane that persists when empty or with one window. ADR-004 §4 forbids empty
  containers and collapses transparent one-child ones, so a pane's identity
  (its capacity) is lost. Needs empty frames or persistent containers (ADR-004
  neutral consequence), i.e. an ADR revision.
- New windows flow to the stack automatically.

Compatibility kept by SL-004: the direction-handler vocabulary can add
`(:swap X)` as an *entry* answer ("full: displace X") without changing
existing handlers.

Related: IDE-002 (swap cursor), IMP-028 (swap across containers), IMP-023
(rule params).
