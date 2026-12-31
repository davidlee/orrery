# IMP-010: Min-size-aware share: rules honour client dimensions_hint

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Deferred by QUE-005. Today a client that refuses its proposed size is
aligned inside its cell by `render`: centred if smaller, top-left if
larger. A larger window overlaps its neighbours.

This item: let `share` (and other rules) read the client's minimum size
from river's `dimensions_hint`, so no child gets less than it accepts.

Trigger: a real client misbehaves in daily use. Collect the cases first;
tune from evidence.

Tension: rules would then depend on observed, asynchronous client state.
Today the plan is a pure function of tree, area and parameters (ADR-004).
Keep hints an explicit plan input, not a lookup inside rules.

## Deferred (user, 2026-12-31)

Moved to `scope:post-v1` (RFC-009's OQ-5): no client that misbehaves is recorded, which is this
item's trigger.
