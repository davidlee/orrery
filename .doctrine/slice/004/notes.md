# Notes SL-004: Nested containers: tree edits, collapse, insertion hint and directional move

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Design triage (2026-12-04, run dr-01a23e82)

- Constraining governance (awaiting user confirmation): ADR-002, ADR-003,
  ADR-004 (§2 traits, §4 canonical form and hint, §5 derived focus, §6
  plan), ADR-005 (per-cell scoping only), POL-001; DEC-018 (directional
  focus and move), DEC-011 (default root keymap; this slice amends it),
  CON-001 / DEC-017 (every operation has a key); REQ-014 (criteria 2, 3),
  REQ-024, REQ-025; CPT-001..004. Inherited from SL-003's locked design:
  edge resize passes to the nearest ancestor that has the edge; arrows
  are reserved for directional operations.
- Open questions: the inquiry map (`doctrine design tree SL-004`).
- Risks:
  - `master-stack` declares axis `:horizontal`, but its stack is vertical
    (`src/model/builtin-rules.lisp:70-72`). A directional move or an
    ancestor climb that reads only the `axis` trait does nothing for
    "down" inside the stack. The axis trait alone may not carry enough.
  - Focus is always a window, so no command can address an ancestor
    container. Once the tree nests, the root's rule cannot be changed
    while a nested window is focused (`set-rule` acts on the focused
    window's container).
  - Arrows become directional, so hidden `overlay` tabs are unreachable
    by the arrow keys; tree-order focus needs other keys.
  - RSK-001 (zero-area window holds focus): nesting widens its reach;
    directional focus is the first focus operation that reads the plan.
- Assumptions:
  - One cell, one output: directional focus is intra-cell.
  - The stored plan survives between manage sequences (SL-003 design),
    so a command may read it.
- Shaping facts:
  - `normalise`, the evaluator and `active-child` are already recursive
    (verified by reading `tree.lisp`, `plan.lisp`).
  - `adopt-window` is the only production caller of `tree-insert`, and
    it places by the seat's focus, not by a stored target
    (`src/wm/wm.lisp:106-115`). The hint's target may differ from the
    focus at insert time.
  - A weight belongs to the place in the parent, not to the item
    (`child` docstring). A move between containers must choose a weight.
  - `tree-container-of` returns the root for an absent window;
    `cycle-rule` depends on it (IMP-021 removes this).
  - Model band: no hymns key matches this model; none loaded.

## Design inquiry notes (2026-12-04)

- Centred master (user, during inq-directional-move): wanted with uneven
  panes (1-2 windows left, 5+ right) and stable membership, so it is a
  built structure `share-h(share-v, master, share-v)`, not a positional
  rule. SL-004's operations can build it by hand. Follow-up candidates,
  not scope: a command that arranges a cell into a preset tree; an empty
  pane that persists (empty frames, ADR-004 neutral consequence);
  promote across panes.
- `master-stack` stays the only multi-axis positional rule; write its
  placement and its direction handler over one slot function (same
  hazard as DEC-021).
- Swap cursor: IDE-002. Swap across containers: IMP-028.
- Centred master, user's leaning (not a decision; non-goal here): the
  structural form, for consistency (compose existing behaviours, no
  parallel ones) and because a cross-container swap (IMP-028) can keep
  both panes' sizes. 'Split at a count' keeps one nice property the
  structure lacks: a remembered large pane with the other taking overflow.
- inq-directional-move, skeleton confirmed by the user (2026-12-04):
  (1) a neighbour in direction D: a window, move within the container; a
  container, enter it; (2) no neighbour: climb to the first ancestor with
  room beside the subtree and land beside it, one step per press, not
  entering what lies beyond; (3) no ancestor has room: nothing happens (no
  i3-style re-orienting of the root). User's reason for (2): pressing the
  same key twice to enter is easy; alternating move and ascend keys to
  become a peer is not.
- inq-directional-move, entry and extensibility, agreed by the user
  (2026-12-04):
  - Landing when W enters container S: axis parallel to the move, the
    near end (first moving right/down, last moving left/up); axis
    perpendicular, or no axis and no handler (`overlay`), by
    `*entry-position*`: `:after-recent` (default; after S's most recently
    focused child, else after the first) or `:last`; nested
    `master-stack`, its handler decides (proposed: from the left W
    becomes master, otherwise bottom of the stack).
  - Entry is one level: W lands in S itself; no i3-style descent.
  - Direction handlers are called with keyword arguments and must accept
    unknown keys, so inputs can be added without touching handlers.
  - No context placeholder in L1. Commands (L5) read the cell, history
    and options and pass plain values; IMP-003 changes only that layer.
    Policies enter L1 as arguments, never as specials read inside L1, and
    are not stored in the tree.
- inq-directional-move, handler vocabulary agreed by the user
  (2026-12-04): three questions (step, beside, entry), answered with a
  position (`:first`, `:last`, `(:before X)`, `(:after X)`, and for step
  `(:swap X)`) or nil. A step answer naming a container sibling means
  enter it; that rule is generic, not per handler. 'room' is renamed
  'beside': it asks about direction, not capacity.
- Capacity and panes (master as a composed tree): IDE-003, not scope.
- inq-directional-move, confirmed by the user (2026-12-04):
  - `master-stack` stays flat, one master, no new params (IDE-003 holds
    the composed form).
  - Handler answers record swap versus movement: master <-> stack is
    `(:swap ...)`; vertical moves in the stack, moves along a share axis
    and along an overlay's order are `(:before/:after neighbour)`.
  - `overlay`: a window at the end of the order leaves the container; an
    `overlay` ancestor is passed over in a climb (beside -> nil). To make
    the window a tab again, move back towards the overlay: it enters.
- User remark (2026-12-04): the next slice probably needs to deal with
  rendering. Waiting on drawn markers: the hint's lifetime (DEC-025), the
  swap cursor (IDE-002), container selection (IDE-004), tab bars and with
  them the auto-normalisation doubt (DEC-026), IDE-001.
- DEC-030: the user confirmed (2026-12-04) swap-next / swap-previous on
  Super+Shift+Next / Super+Shift+Prior, which was the agent's reading.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: <yyyy-mm-dd> · <PHASE-NN | stage> · <head-commit>

### Produced

### Learned

### Open
