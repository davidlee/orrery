# Tree shaping commands

## Context

A navigation survey (2026-12-06) compared orrery's bound commands against i3,
sway and xmonad. Two findings shaped this slice.

**The selection has no structural verbs.** `select-parent` / `select-child`
raise a selection, chrome already draws its outline (`outlined-container`,
DEC-081), and DEC-073 already decides the semantics a container-level command
follows — "act on the selection's container, keep the selection, lower the
level by any lineage shortening". Two edit entry points implement that in
`src/commands/commands.lisp`: `edit-selected-container` (a container-to-container
function, used by `set-rule` / `cycle-rule`) and `edit-focused-window` (an item
inside its container, used by `move-*`, `swap-next`, `swap-previous`,
`promote`). Every *movement* verb has only the second. So i3's core pane idiom
("focus parent, then move or swap the container") has no equivalent: the user
can select a pane and look at it, but cannot move it.

**Whole families of cheap ordering verbs are absent.** The tree supports
reordering within a container (`move-child` with `:first`, `:last`, `:swap`),
but only `tree-swap` (siblings, no wrap) and `tree-promote` (to first) expose
it. There is no rotate, no mirror, no equalise, no wrap.

What makes this a slice and not a wish list: every candidate below is a pure
edit over primitives that already exist — `lineage`, `neighbour`,
`reorder-window`, `replace-children`, `edit-selected-container`, `edit-tree`,
`focus-window` — plus a nullary `defcommand`, as `swap-next` and `focus-next`
already are. The tree edits are already item-agnostic (verified by reading
`src/model/tree.lisp` and `src/model/direction.lisp` on 2026-12-06):

- `tree-window` excludes only NIL and `:root`, so a container passes as a
  target;
- `tree-move` starts from `(rest (lineage tree item))`, so given a container it
  moves that container among its parent's children and climbs beside it;
- `tree-swap` / `tree-promote` go through `edit-holder`, whose `fn` receives the
  holding container and the child struct whose item is the target, so given a
  container they swap or promote *that* container among its siblings.

So container movement needs no new tree edit at all. What is missing is the
resolve step — which item the command names — and the registrations.

## Scope & Objectives

Settled in design (DEC-158..DEC-168, DEC-174..DEC-177; DEC-175 supersedes DEC-164, DEC-176 supersedes DEC-159); the design run carries the detail.

1. **The raised selection takes the movement verbs** (DEC-158, DEC-176,
   DEC-177). `move-*`, `swap-next`, `swap-previous`, `promote`, `demote`,
   `grow-*` and `shrink-*` act on the
   outlined container (selection level 1 or above) when there is one, and the
   focused window otherwise — the shipped verbs are extended, no
   `move-selection-*`. DEC-073's level-0 rule is not reused for movement.
   After the edit the selection is `selection-of` the same item in the new
   tree. A move never rebuilds the moved item, so in a normalised tree it is
   found by identity; if `normalise` removes or rebuilds it (a tree the cell
   holds un-normalised, such as a one-child `share-v` that collapses), the
   outline drops rather than land on another container.
2. **Moving with no place anywhere** (DEC-175). When neither the step nor the
   climb gives a place, the root's rule has an axis (`share-h`, `share-v`),
   the side runs across it and another window remains, the whole
   arrangement is wrapped with the item in a new root of that side's rule
   (`share-h [a b c d]`, `move-down` on `b` → `share-v [share-h [a c d], b]`).
   A `master-stack`, `tabbed` or `overlay` root never wraps.
3. **Sibling focus stepping** (DEC-162): `focus-next-sibling` /
   `focus-previous-sibling` step from the selected item (outlined container,
   else focused window) to its sibling, wrapping, focusing the sibling's
   focus-history window. The step always selects the sibling it lands on
   (DEC-165): a container sibling is outlined whatever the origin, a window
   sibling gives level 0.
4. **Container shaping on the selection** (DEC-161): `rotate-next` (each
   child to its next place, the last to first; DEC-166), `rotate-previous`,
   `mirror` (reverse child order) and
   `equalise` (every child of the one container to weight 1), through
   `edit-selected-container` under DEC-073. Weights travel with children;
   focus does not move. Mirror reverses visual order in `share-h` / `share-v`;
   in `master-stack` it changes which window is master — it is not a route to
   a master on the right (IMP-080).
5. **Wrap, promote, demote** (DEC-160, IMP-079): `swap-next` / `swap-previous`
   always wrap by moving the item to the other end, the others keeping their
   order. `promote` keeps its toggle of the top two; `demote` moves to last
   place and, on the last child, swaps with the previous.
6. **Default bindings** (DEC-163): root `Super+period` / `Super+comma` sibling
   focus, `Super+Ctrl+Return` demote, `Super+o` a sticky `shape-mode` (`Right` /
   `Down` rotate-next, `Left` / `Up` rotate-previous, `m` mirror, `e`
   equalise, `space` leaves; DEC-166). The mode eats unbound keys and
   binds `Super+i`, `Super+Shift+i`, `Super+period` and `Super+comma` itself
   (DEC-168). Clear of SL-012's
   pointer bindings and `Super+Shift+Tab`, and SL-013's `Super+f` / `Super+m`.

## Non-Goals

- **Directional window swap** (`swap-window-left/right/up/down` over the
  plan). It is cheap *once* SL-012 PHASE-07 lands `tree-swap-windows`: four
  registrations over `plan-neighbour` plus that edit. Deferred to keep this
  slice free of a dependency on an unstarted slice.
- **Swapping the selection with a container *elsewhere*** (a direction rather
  than a sibling). Swapping with a sibling is free — `tree-swap` given a
  container does exactly that — but a directional swap needs a container-level
  neighbour in the published plan, which today is window-addressed
  (`plan-neighbour`). That is IMP-076's other half.
- **Moving a container to another context** (IMP-077): context membership is
  per-window, and a container is cell-local structure. Real design.
- Tab stepping (IMP-032), weight presets (IMP-018), marked/named windows
  (IDE-002, IMP-058), master-stack master position and entry (IMP-080),
  urgent focus (IMP-078, blocked on river), floating (IMP-053), directional
  focus between containers at the selection's level (IDE-008), selection
  extension (IDE-007), selection-steered insertion (IDE-011).
- Changing what the selection outline looks like, or where it sits in the
  chrome stack.

## Affected surface

- `src/model/tree.lisp` — rotate, mirror, equalise and demote edits; wrapping
  `swap-position`.
- `src/model/direction.lisp` — `tree-move`'s no-place fallback (DEC-175).
- `src/model/resize.lisp` — `tree-move-edge` documented for an item (DEC-177).
- `src/model/plan.lisp` — `recent-window`, a seat's most recent window in a
  container. Chrome's `active-window` (the window a tab shows) is unchanged.
- `src/model/selection.lisp` — `selected-item`, `selection-of` (a selection
  naming a window and one of its ancestors) and `sibling-step` (DEC-176,
  DEC-162).
- `src/commands/commands.lisp` — `edit-through-seat-selection` (generalised
  from `edit-selected-container`), `edit-selected-item`, the new commands,
  `shape-mode` and `*root-keymap*`.
- `src/packages.lisp` — exports.
- `t/tree.lisp`, `t/direction.lisp`, `t/commands.lisp`, `t/selection.lisp`,
  `t/plan.lisp`, `t/context.lisp`, `t/layers.lisp` (facade exports),
  `t/properties.lisp` (the generated promote edit) —
  behaviour tests; `t/fixtures/selections.lisp` (registered in
  `orrery.asd`) and `t/fixtures/wm.lisp`.
- `README.md` — the default key table and a `shape-mode` table.
- `scripts/perturb-defaults.lisp` — a `shape-mode` row, as `resize-mode` has.

## Risks and open questions

All scope questions (OQ-1..OQ-5) are settled by DEC-158..DEC-168, DEC-174 and the
design run's inq-6 / inq-8.

- **Selection after a move** (was "lineage lengthening"). Resolved by
  DEC-176: the kept selection is `selection-of` the moved item in the new
  tree; it survives whenever the item does, and drops when `normalise`
  removes it. Still the main correctness risk;
  a test asserts two consecutive moves keep the same container selected, by
  container id, including a move that collapses the old parent and the
  DEC-175 wrap, and a command test checks it through the cell's stamping
  (RSK-011).
- **Root wrapper left when an item moves back in.** Accepted (DEC-174, which
  supersedes DEC-167): `tree-move` does not hoist and a wrap promises no
  round trip. The state exists today and belongs to IDE-010.
- **Pre-existing gap:** `split-mode` and `group-mode` have no perturbation row.
  Filed separately, not fixed here.

## Verification and closure intent

- Unit tests state behaviour, not shape (STD-002): a three-child `share-h`
  rotates to a given order; mirror twice is the identity; equalise makes the
  plan's widths equal; focus-sibling wraps from the last child to the first;
  one press of each rotation and of mirror gives its own order, weights
  attached; moving a selected container leaves every leaf and every weight
  inside it intact, while the container's own weight is 1 wherever it enters
  a container or is wrapped.
- No-op paths return the same tree by identity (`eq`), as every tree edit must.
- The selection survives two consecutive geometry-changing presses (RSK above).
- Each new command is reached through a key the test binds itself
  (STD-001); the shipped bindings are not pinned by a test (REQ-004): the
  perturbation run shows no test depends on them, and an audit check (VA)
  reads the shipped keymaps against DEC-163, DEC-166 and DEC-168. SL-012's bindings are untouched.
- A one-child container is an `eq` no-op for the wrapping swap, both
  rotations, mirror, promote and demote.
- Sibling focus walks `share-h [a, T[b c], d]` as a → T → d → a, both ways
  (DEC-165).
- `just lint` with zero warnings (POL-001), `just test`, `just integration`,
  `just style-independence`, and the default-perturbation run green (POL-002).
- Root and void cases (inq-6): root outlined or no focus — movement and
  sibling focus are `eq` no-ops keeping the selection; shaping reaches the
  root.
- REQ-014 gains appended criteria (selection movement, no-place wrap, swap
  wrap, demote, sibling focus, shaping) through a REV at reconcile; REQ-025
  unchanged. At close IMP-079 is done and IMP-076 narrows to its
  directional-swap half.

## Summary

Cheap, self-contained, no new model concept: the selection finally gets
structural verbs, and four one-container ordering edits (`rotate` both ways,
`mirror`, `equalise`) plus `demote` and a wrapping sibling swap round out the
"reshape it by hand" surface PRD-001 §2 already promises. The selection verbs
extend the shipped commands (DEC-158), and a move with no place wraps the
arrangement of a `share-h` or `share-v` root (DEC-175).

## Follow-Ups

- **SL-012 PHASE-07:** author the place-and-weight swap as `tree-swap-items`
  over `child-item`, not windows. DEC-124's two-replant construction is already
  item-agnostic; doing it now costs nothing and hands IMP-076 its directional
  container swap. Not a blocker for this slice.
- Filed from the survey: IMP-076 (selection takes move and swap), IMP-077
  (container to context), IMP-078 (urgent focus, blocked on river), IMP-079
  (wrapping sibling swap), IMP-080 (master-stack position and entry), CHR-018
  (DEC-011's keymap is stale).
- RFC-002 (navigation and manipulation ergonomics) sequences this slice against
  SL-012, SL-013 and the backlog items above.
