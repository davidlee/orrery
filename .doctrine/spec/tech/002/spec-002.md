# SPEC-002: Arrangement engine

<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

The arrangement engine is the pure L1 part of orrery that decides where
windows go. It holds a cell's layout tree as a value. It edits the tree by
pure functions. It evaluates the tree into the plan, and it turns the plan
into operations. It sends nothing and stores nothing. The cell that holds
the tree and the stored plan, the manage sequence that calls the engine, and
the appliers that send its operations are all owned by the parent,
SPEC-001.

Posture: retrospective. Everything below describes shipped code unless it is
marked **planned**, or listed under § Concerns as a gap. Terms follow
PRD-002 § The layout tree and § Geometry and the plan.

```
   commands (L5) ──edit fn──► edit-tree (cell, SPEC-001)
                                 │ tree → tree, pure, then normalise
                                 ▼
   layout tree ── evaluate(tree, area, history, style) ──► plan
                                                            │
       ┌──────────────────────┬─────────────────────────────┤
       ▼                      ▼                             ▼
  arrange-operations   render-operations        plan-neighbour, plan-placement
  (:propose …)         (:show :position         (directional focus, group,
       │                :hide :top)              queries: on a fresh plan)
       └──────► appliers (L2, SPEC-001) ──► river
```

Placement: component level. Parent SPEC-001 (orrery WM process).
It descends from PRD-001 and realises REQ-008 to REQ-011, REQ-014, REQ-024
and REQ-025. ADR-004 sets the model, and CPT-002 to CPT-004 name its
concepts.

## Responsibilities

- Hold each cell's arrangement as an immutable layout tree in canonical
  form.
- Define the rule contract: a placement function named by a symbol, its
  traits and its four rule handlers.
- Provide the built-in rules.
- Provide pure tree edits.
- Evaluate a tree into the plan.
- Answer plan queries: directional focus and a window's placement.
- Turn a plan into operations.

## Structure

All files are in `orrery.model` (L1, ADR-003). Each one is anchored to this
spec.

| file | holds |
|---|---|
| `src/model/tree.lisp` | `container` and `child` values, lineage and `replant`, `normalise`, the edits other than move and resize |
| `src/model/rule.lisp` | `placement`, `rule-traits`, `rule-axis`, `rule-handler`, `axis-step` |
| `src/model/builtin-rules.lisp` | `share-h`, `share-v`, `master-stack`, `overlay` and their traits |
| `src/model/direction.lisp` | default and `master-stack` step, beside and entry handlers; `entry-anchor`; `tree-move`; `plan-neighbour` |
| `src/model/resize.lisp` | edge-move handlers, `clamp-transfer`, `trade-weight`, the climb, `tree-move-edge` |
| `src/model/plan.lisp` | `evaluate`, `active-child`, the plan and container-entry values, `arrange-operations`, `render-operations` |
| `src/model/geometry.lisp` | the rational `rect`, `split-weighted`, `round-rect`, `sendable-rect-p`, `align` |
| `src/model/lists.lisp` | list helpers (`neighbour`, `swap-members`, `params-with`) |

Not anchored here:

- `src/wm/cell.lisp` (SPEC-001): it holds the tree, the stored plan and the
  insertion hint. `edit-tree` is the only tree writer. It also holds the
  policy variables `*rules*` (the cycle order) and `*new-window-position*`.
- `src/commands/commands.lisp`: cited in § Command surface, not anchored
  (§ Decisions).
- `src/model/style.lisp`: SL-005 owns it (**planned**, § Concerns).

## The layout tree

ADR-004 §1, §3 and §4; CPT-002.

```
container = (rule, params, children)     rule: a symbol; params: a plist
child     = (item, weight)               item: a container or a window
```

- **Values.** Every slot is read-only. Constructors copy their list
  arguments. The engine cannot see the WM's window struct: any object that
  is not a container is a window, so tests use symbols. Weights and numeric
  params are rationals; a float is converted on entry, and a non-positive
  weight is a type error. A weight belongs to the child (the place), not to
  the item.
- **Lineage** (DEC-023). `(lineage tree window)` is `(window parent … root)`,
  innermost first, or nil. `(replant lineage new)` rebuilds only the
  containers on the lineage and shares every other subtree. Every edit
  traverses the tree this way. Lookup assumes that each item occurs once in
  the tree.
- **Canonical form.** `normalise` works bottom up. It drops an empty
  container. It replaces a transparent container that has one child with
  that child's item, which keeps the weight of the place. It never removes
  or collapses the root. Every edit ends with exactly one `normalise`
  (REQ-037).
- **Unchanged means `eq`.** An edit that changes nothing returns its input
  tree (REQ-037).
- **Edit targets** (DEC-020). A container-level edit names `:root`, or a
  window, which stands for the container that holds it. One resolver
  (`target-lineage`) handles both. An absent window leaves the tree
  unchanged, and nil is a type error. A window-level edit takes a window,
  never `:root` (REQ-036).

## Rules

ADR-004 §2; CPT-003; DEC-021; DEC-022.

```
rule : (children params rect active) → (placement …)    one per child, in order
placement = (rect, visible-p)
```

- A rule is any symbol whose function obeys this signature. It works in
  exact rationals and does not round. It reads no focus and no WM state.
  The evaluator passes it the active child.
- The container stores the symbol, and the evaluator calls through it each
  time. So redefining the function at the REPL changes the next plan
  (PRD-001 REQ-001). There is no definer macro and no registration step.
- The evaluator checks the result as a whole. It must be a proper list of
  exactly one placement per child, and every rect must be sendable (it fits
  signed 32-bit integers after rounding). Otherwise the evaluator signals
  `invalid-placements`, which names the rule (REQ-034). SPEC-001 § Failure
  containment says what happens next.

### Rule traits

Traits are stored on the rule's symbol (`(setf (rule-traits 'r) …)`) and are
read each time they are used. A symbol with no traits gets the defaults: no
axis, not transparent, default handlers.

| trait | read by |
|---|---|
| `axis`: `:horizontal`, `:vertical` or nil | `share-h` and `share-v` placement (via `rule-axis`); the default handlers (via `axis-step`) |
| `transparent-p` | `normalise` (collapse); `tree-group` (the already-grouped check) |
| `move-edge`, `step`, `beside`, `entry` | `rule-handler`: names the handler, or nil for the default |

The axis has one source (DEC-021). A share rule whose axis is nil signals
inside the rule, so the evaluator contains it like any other rule failure.

### Rule handlers

A rule handler answers one question about its own container. It is named
by a symbol and called through that symbol (REQ-035).

| question | called as | answers |
|---|---|---|
| move-edge | `(container child edge delta)` | a container: the edge is mine. `eq` to the input: mine, but it cannot move. nil: not my edge |
| step | `(container child side &rest inputs)` | `(:swap s)`, `(:before s)`, `(:after s)`, or nil: no step here |
| beside | `(container child side &rest inputs)` | `(:before child)`, `(:after child)`, or nil: no place here |
| entry | `(container side &rest inputs)` | `:first`, `:last`, `(:before x)`, `(:after x)`; never nil |

- **nil climbs.** For step, beside and move-edge, nil means "not in this
  container": the caller asks the next container up the lineage.
- **No container tests.** A handler never asks whether a sibling is a
  container. When a step names a container sibling, `tree-move` enters it.
- **Inputs are open.** They are declared `&rest inputs &key
  &allow-other-keys`, so new inputs need no handler change. Today they are
  `:history` (windows, most recent first) and `:entry-position`
  (`:after-recent` or `:last`). Handlers pass them on unread to
  `entry-anchor`, their only reader. The engine reads no special variable
  for a policy; policy arrives as an input.
- **Defaults** come from the axis. Along the axis, step goes to the
  neighbour, beside goes before or after, and entry goes to the near end.
  Across the axis, step and beside answer nil, and entry goes after the
  `entry-anchor`. A rule with no axis steps in child order and answers nil
  to beside. So `overlay` walks its tabs in order, and a climb passes over
  it.
- **`swap` and `before`/`after`** can give the same tree. The answer records
  what the move means, for later use such as animation (DEC-024).

### Built-in rules

| rule | places | axis | transparent | handlers |
|---|---|---|---|---|
| `share-h` | side by side, widths by weight | `:horizontal` | yes | defaults |
| `share-v` | top to bottom, heights by weight | `:vertical` | yes | defaults |
| `master-stack` | first child on the left at `:ratio` (default 1/2) of the width; the rest stacked on the right by weight; a lone child gets the whole rect | nil | yes | all four its own |
| `overlay` | every child gets the whole rect; only the active child is visible | nil | no | defaults |

- `master-stack` has two axes, so it declares none and names all four
  handlers (DEC-022). `master-and-stack` is the one source of roles.
  - The master's `:right` edge and a stack window's `:left` edge move
    `:ratio`. A stack window's `:top` and `:bottom` edges trade weight inside
    the stack.
  - A step swaps the master with the stack's entry anchor, and back.
  - Entering from the left (travelling `:right`) makes the newcomer the
    master.
- `overlay` declares no handlers. So resizing a tab resizes the overlay in
  its parent (DEC-028).
- Changing a container's rule keeps its params, children and weights. So
  cycling rules and coming back gives the same plan (PRD-001 REQ-008).

## Tree edits

Every edit is a pure function `tree → tree` that ends in one `normalise`.
Commands reach them through `edit-tree` (SPEC-001).

| edit | effect |
|---|---|
| `tree-insert tree window position` | Adds the window at weight 1. A tree position is `:first`, `:last`, `(:before w)`, `(:after w)` or `(:beside target side)`. An absent reference means `:last`. A window that is already present leaves the tree unchanged. |
| `tree-remove-windows tree windows` | Drops each window and normalises once. Other weights are untouched. |
| `tree-swap`, `tree-promote` | Reorder within the window's own container at any depth. No wrap-around. Each child keeps its weight. |
| `tree-set-rule`, `tree-set-param` | Change the target's container. Children and weights are kept. |
| `tree-group tree anchor members rule` | Replaces the anchor with a new container of `rule` holding `members` in order, and removes the other members from where they were (DEC-026). |
| `tree-move tree window side &rest inputs` | Directional move (DEC-024). |
| `tree-move-edge tree window edge delta` | Edge resize (DEC-017, DEC-028). |

- **Beside.** `(:beside target side)` asks the beside handler of the
  target's container.
  - A position: the window goes there.
  - nil: `group-children` wraps the target and the newcomer in
    `share-h` (left, right) or `share-v` (top, bottom).

  The insertion hint reaches the tree only by this route.
  `(policy-position policy focused hint)` gives `(:beside target side)` when
  the hint's target is the focused window. Otherwise it follows
  `*new-window-position*` (SPEC-001's cell): `:after-focused`, `:first` or `:last` (DEC-025).
- **Group weights.** The group takes the sum of the weights of its members
  that were siblings of the anchor. Inside the group, those siblings keep
  their weights when there are two or more. Every other member gets weight 1.
  - A one-member group under a transparent rule would be undone by
    `normalise`, so the edit returns its input.
  - If the rule is transparent and the members are exactly the children of
    a container below the root, in order and under that container's own
    rule, the edit returns its input.
- **Directional move.** `tree-move` works in three stages.
  1. *Step.* Ask the window's container. A window sibling: move among
     siblings, and the weight goes with the window. A container sibling:
     *enter* it at its entry answer.
  2. *Climb.* Ask each ancestor's beside handler about the child that holds
     the window, going up. At the first answer, place the window there.
  3. Otherwise the tree is unchanged.

  One press moves one step. Entering or climbing arrives at weight 1. The
  root is never re-oriented. The edit does not touch focus.
- **Edge resize.** `tree-move-edge` climbs the lineage, asking each
  container's move-edge handler. The default handler trades weight with the
  sibling that shares the edge, through `clamp-transfer`.
  - `delta` is a fraction of the moving container's extent. The same `delta`
    is offered at every level.
  - No side may shrink below `*minimum-share*` (1/20).
  - The child that grows is the whole subtree that holds the window.

## Evaluation and the plan

ADR-004 §5 and §6; CPT-004; DEC-035.

`(evaluate tree area history style)` → plan. It is pure: no state, no
sends (REQ-038).

- **Walk.** The walk is pre-order. An empty container adds nothing, and its
  rule is not called. For each container:
  - The active child is `(active-child container history)`: the child that
    holds the most recently focused window in it, else the first child. It
    is derived, never stored (ADR-004 §5).
  - The rule is called through its symbol, and its result is checked
    (§ Rules).
  - A child is visible when its placement is visible and its container is
    visible. A container child is evaluated in its tile. A window child goes
    through the leaf step.
- **Leaf step** (`leaf-placement`). This is the only place where a window's
  geometry becomes final. `round-rect` rounds the four edges (CL `round`,
  halves to even). This keeps neighbours an exact partition. A rect that
  rounds to no area is hidden. A hidden window keeps its rect.
- **The plan** is a struct:
  - `plan-windows`: `((window . placement) …)` in tree order, one entry per
    window in the tree, with integer rects.
  - `plan-containers`: one `container-entry` per non-empty container, in
    pre-order, root included. Each holds its container, its rounded rect,
    its visibility and its active child.
  - `plan-style`: the style the plan was evaluated with.

  `(make-plan)` is the empty plan. A failed evaluation gives the empty plan,
  never part of one (DEC-035).
- **Planned (SL-005).** `style` is stored but no code reads it yet. The
  `reserve` slot of a container entry is never filled. Gaps, padding and
  reserved rings will be applied in the evaluator, after the rule and
  outside it. Rules will not see them.
- **Inputs.** The engine does not choose its inputs. SPEC-001's
  `plan-inputs` gives the area, the primary seat's focus history and
  `*style*`, so a fresh plan and the next stored plan agree (DEC-032).

## Plan queries and operations

- **`plan-placement plan window`**: the window's placement, or nil.
- **`plan-neighbour plan window side`**: directional focus (DEC-018,
  DEC-027).
  - The window's own rect is read even when it is hidden.
  - The candidates are the other visible window entries.
  - The answer comes from the strictly-beyond candidates, else from all
    candidates beyond. It is the nearest centre by squared distance, and a
    tie goes to the earlier plan entry.
  - Centres are compared doubled, so all arithmetic stays in integers.
  - There is no wrap-around: nil at the edge.
  - Commands that read geometry call it on a *fresh plan*, evaluated on
    demand and stored nowhere (DEC-032, SPEC-001).
- **`arrange-operations`** and **`render-operations`** turn a plan into
  operations. The operation vocabulary, the appliers and when each step
  runs are SPEC-001 § Operations and appliers.
  - Only windows that have area are proposed.
  - Render aligns a client's reported size within its rect: centred when
    smaller, at the origin when larger (QUE-005).
  - `(:top focused)` comes last, and only for a visible entry.

## Command surface

These commands are in `src/commands/commands.lisp` (L5). They gather inputs
from the current seat and cell, and they call one edit or query. They decide
nothing themselves (ADR-003). The file is cited here, not anchored.

| command(s) | engine call |
|---|---|
| `swap-next`, `swap-previous`, `promote` | `tree-swap`, `tree-promote` |
| `set-rule`, `cycle-rule`, `cycle-root-rule` | `tree-set-rule`. The target is the focused window, else `:root`. The cycle order is `*rules*` (DEC-029). |
| `move-<side>` | `tree-move`, with the seat's history and `*entry-position*` |
| `split-<side>` | sets the cell's insertion hint; no tree edit |
| `group-<side>` | `plan-neighbour` on a fresh plan, then `tree-group` under `side-rule` |
| `focus-<side>` | `plan-neighbour` on a fresh plan |
| `grow-<side>`, `shrink-<side>` | `tree-move-edge` by `*resize-step*` (1/20) |

The default keys are DEC-030. `focus-next`, `focus-previous` and `focus-last`
walk the tree order or the focus history. They belong to the input spec
(IMP-034 item 3).

## Concerns

- **Settled records that now say something false.** Their revisions are owed
  at SL-004's reconcile.
  - CPT-003 and ADR-004 §2 still give `master-stack` an axis (DEC-022 removed
    it). They also say that `overlay` ignores edge moves (DEC-028 changed
    that).
  - CPT-004 still describes the plan as an alist (DEC-035).
  - DEC-018's rule for the axis of directional move was replaced by DEC-022
    and DEC-024.

  This spec follows the code and the later decisions.
- **The group weight rule differs from DEC-026's note.** DEC-026 flagged its
  note as an agent proposal. The code follows SL-004's design.
- **Rule traits are a second contract** (ADR-004). A rule that declares the
  wrong axis or transparency misbehaves in edits and handlers. Nothing
  checks traits against placement, except the property tests on the
  built-in rules.
- **Zero-area windows** (RSK-001, deferred). A window whose rect rounds to
  no area is hidden but can still hold focus. Directional focus cannot
  select one, but it can start from one. Under nesting, alternate resizes
  can shrink a share until it rounds to zero pixels.
- **Unbounded rules.** A rule that recurses without bound escapes as a
  `serious-condition` and is not contained (RSK-003, SPEC-001 § Concerns).
- **Not built:**
  - the rules `run` (a scrolling strip) and `grid`;
  - a right-hand or centred master (`master-stack` has no `:side`; PRD-001
    REQ-009 asks for one);
  - "new window becomes the master" as a setting;
  - floating windows (ADR-004 §7);
  - one tree per output and context (ADR-005; there is one cell today).
- **SL-005 is in flight.** It adds style, gaps, padding, reserve and
  container entries that carry a reserve (DEC-033 to DEC-039). This spec
  covers what has shipped. SL-005's reconcile folds the rest in, and decides
  whether `style.lisp` is anchored here (IMP-034).
- **Plan readers are not in the facade.** The `orrery` package exports
  `cell-plan`, but not `plan-windows`, `plan-containers` or the
  container-entry readers. Inference: this is unfinished SL-005 work, not a
  design choice.

## Hypotheses

- One trait (`transparent-p`) is enough to decide both collapsing and
  "visibly a container". `share` containers vanish with their second-last
  child, and `overlay` containers persist, and the user is expected to find
  that pleasing (SL-004 design, carried risk).
- One `delta` offered at every level of the climb feels right, even though
  an outer edge then moves more pixels per press (SL-004 design).
- A rule never needs more than its children, params, rect and active child.
  New inputs to rules would change the rule signature, unlike handlers,
  whose inputs are open.

## Decisions

- **Spine.** `parent = SPEC-001`, `descends_from = PRD-001`, component
  level (IMP-034).
- **The cell is SPEC-001's.** The engine is pure. The cell's storage rules
  (one tree writer, two plan writers, the stored plan names only live
  windows) are manage-sequence invariants (SPEC-001 § Decisions).
- **`plan.lisp` is anchored here.** The evaluator, the plan and the decisions
  that produce operations are arrangement. SPEC-001 cites them in its table
  of operations.
- **Commands are cited, not anchored** (user, 2026-12-04). The file mixes
  arrangement commands with seat commands and the default keymap, and the
  input spec has not been written yet (IMP-034 item 3). The question is
  settled when that spec is written: anchor, split the file, or leave it
  shared.
- **Contracts that later slices must keep are requirements** (user,
  2026-12-04): the rule contract (REQ-034), the handler contract (REQ-035),
  edit targets (REQ-036), canonical form after every edit (REQ-037), and
  the plan being complete and exact (REQ-038). The built-in rules' tables
  and the defaults stay prose. They are the current design, and a slice may
  change them with reason.

Project-global decisions: ADR-003 (layers), ADR-004 (the tree, rules and
plan), ADR-005 (cells; not built). Slice decisions: DEC-017 to DEC-032,
DEC-035.

## Verification

- Unit (`just test`, no compositor; PRD-001 REQ-024):
  - `t/tree.lisp`: edits, lineage, `normalise`.
  - `t/rules.lisp`: the built-in rules, traits, resize handlers.
  - `t/direction.lisp`: handlers, `tree-move`, `plan-neighbour`.
  - `t/plan.lisp`: evaluate, the plan struct, operations, `invalid-placements`.
  - `t/geometry.lisp`, `t/lists.lisp`.
- Properties (`t/properties.lisp`, DEC-031). Each one is checked with an
  oracle that does not use the code under test:
  - windows are conserved;
  - canonical form holds (`canonical-form-p`);
  - an unchanged edit returns its input;
  - handlers agree with geometry;
  - directional focus lands beyond the start, or nowhere;
  - the focused window stays visible;
  - edge moves trade sums and keep the floor.
- Fixtures: the named-tree catalogue (`t/named-trees.lisp`), tree literals
  (`t/tree-literal.lisp`) and hand-built WMs (`t/fixtures.lisp`).
- Integration (`just integration`, headless river): windows report the
  plan's rects (`t/arrangement.lisp`).
- Not covered: rules defined by a user (only the traits of the built-in
  rules are tested against geometry).

## Open Questions

- **OQ-1: Container selection** (IDE-004, DEC-029). Only the root and the
  focused window's container can be reached by key. Choosing an inner
  container would let the edits that take a target reach any container.
  It may also set the lifetime of the insertion hint.
- **OQ-2: Swap across containers** (IMP-028, IDE-002). A swap that keeps
  each place's size, and a swap cursor, would add a step answer or an edit.
  Would either change the handler contract (REQ-035)?

## Terms

Terms follow PRD-002 § The layout tree and § Geometry and the plan. This
spec adds no terms. Code names that are not terms (`replant`, `entry-anchor`,
`fresh-plan`, `plan-neighbour`) are identifiers, not glossary entries.
