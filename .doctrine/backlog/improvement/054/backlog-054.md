# IMP-054: Re-price DEC-017: pointer drag on tiled windows is a parameter session, not stored geometry

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From `docs/GLIVER-VS-ARGEN.md` §5.12 (T2 versus T3), re-read against the tree as
built.

DEC-017 deferred pointer drag on tiled windows, taking keys-only resize as v1.
That estimate predates ADR-004's tree: the work it assumed — "map a pointer delta
onto whatever this layout means by an edge" — is now `tree-move-edge`, which is
already `(tree window edge delta)` with `delta` a fraction of the container's
extent, with per-rule handlers (`move-divider`, `trade-weight`,
`master-stack-move-edge`). A T2 drag session is therefore:

```
op_start_pointer → snapshot cursor, edges, window, the tree's revision
op_delta         → (tree-move-edge tree window edge (/ delta extent))
```

The plan stays `(windows, area, params) → rects`; the drag edits params between
evaluations and nothing new is stored per window. What is genuinely new is the
session itself, and the note names both wrinkles:

- **Grab identity.** The tree can be replaced under a live grab — a key command,
  a context switch, a different rule at the same container. Umbriel keeps an
  `ownerLayout()` on the grab for exactly this. An `eq` on the rule symbol will
  not do it; the session needs to detect that the tree it dragged is gone.
- **Client-redraw lockstep.** A frame must not be shown with a buffer stretched
  to a box the client has not drawn for. Umbriel's `deferred` flag exists for
  this; orrery's render currently proposes and positions without such a fence.

So the item is: **re-decide DEC-017 rather than inherit "deferred, expensive"** —
either take T2 now that its cost is one session plus two guards, or record why it
stays deferred with the corrected estimate.

Explicitly not this item: T3 (per-window stored geometry, gliver's manual mode).
It buys arbitrary placement and costs the derived model, the single meaning of
"left", and reflow. The tree already gives T2 without it, and floating
(IMP-053) gives the useful part of T3 for the windows that want it.

Trigger: the author finds key-only resize insufficient in daily use, or the
floating slice lands, whichever is first.

## Relations

- References DEC-017, REQ-016, CON-001, PRD-001 §6.
- `after` IMP-051 — a drag's edge vocabulary should not be re-cut per rule.
- Related to IMP-053 (floating drag is a different path: the box is the state).

## Resolution (2026-12-07)

Done by SL-012: T2 taken. Super+right-drag `drag-resize` moves edges through
`tree-move-edge` (DEC-120, DEC-123); grab identity is `drag-live-p` (DEC-127,
DEC-133). DEC-017 amended at SL-012 reconcile (RV-064 F-8).
