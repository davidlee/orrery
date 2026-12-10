# IMP-113: Commands resolve the cell that shows their window: classify the current-cell sites

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-08 from the RFC-003 interrogation (its Outcome section). The
first step toward pads, pinned windows and tiled composition, and it changes
no behaviour.

## Why

`current-cell` (32 call sites, most in `src/commands/commands.lisp`) answers
three questions at once:

| meaning | examples |
|---|---|
| which cell shows the window | `render`, hit testing, the selection outline |
| which cell holds what a command acts on | split, move, toggle floating, close |
| the sequence | switch context, where a new window lands |

They are the same cell today. They stop being the same when a second context
is on screen: a pad or pinned layer (IMP-114), or a context embedded in
another's tree (IDE-024).

## Sketch (not agreed)

- One function answers "which cell holds this window, as shown". It returns
  the cell, not the tree: commands also need the floating list, the insertion
  hint and the tree writer.
- It reads the answer from the plan that shows the window. A window can be in
  several contexts, so a search of the contexts is ambiguous.
- Today it always answers the current cell, so the existing tests hold
  unchanged.
- Classify each `current-cell` site as shown, acted-on or sequence, and give
  each meaning its own name.

Proposed rule for the acted-on sites (RFC-003 Outcome, refined 2026-12-10)
confirmed in shape, not yet site by site:

- A command acts in the cell that **holds** the focused item.
- What the command does is split by subject, not by window versus tiles: the
  **selection's tree** (the item, its container, its siblings) versus the
  **sequence** (which context is current, what a new window joins).
- Once IMP-093 gives pads floating containers, the tree and container commands
  — split, move, group, cycle-rule, rotate, unwrap, select-parent,
  focus-sibling — apply *inside* a floating container. "About tiles" is
  therefore the wrong axis; "in the selection's tree" is the axis.

Evidence: RFC-003's identity audit §5 lists the sites that infer a structure
from "the current cell".

## Refinement, 2026-12-10 (RFC-003 review)

- **IMP-058 lands first** (revised 2026-12-10, see its own sequencing note). The
  selection anchor names a container by id, so this item resolves *which cell*,
  and the id lookup is left to the caller. An `eq` tree in the anchor would
  have been migrated here and again at IMP-093.
- **Hold versus show.** Three cells can answer for one focused window: the cell
  that holds it, the cell that shows it (a pad, the pinned layer, a later
  embedded context) and the sequence's current cell. The resolver must be able
  to say which; `fresh-plan`'s "the toggle reads its context's cell" is the
  precedent for reading a cell that is not current.
- **Two sites the item did not have.** `press-strip`
  (`src/wm/seat.lisp:129`) guards `(eq cell (strip-activation-cell activation))`
  against `(current-cell wm)` — the same `eq`-cell class as c4's elision
  feedback, so a press on a pad's strip would be dropped. `click-focus`
  (`:101`) reads `(current-cell)` when it records the click; a click on an
  overlay window must record the **shown** cell, or focus recency is filed
  against the wrong one. `send-focus` (`:233`) asks the same question.
- **Counts, and how they differ.** A word-boundary search for `current-cell`
  finds 35 occurrences in `src/`: 34 once the definition (`src/wm/context.lisp`)
  is removed, and **32 uses** once the two package exports
  (`src/packages.lisp`) are removed as well. RFC-003 states 34, which is the
  line count rather than the use count; both are right about a different thing,
  which is exactly why the plan must state its basis. `container-p` has 31
  occurrences, 9 in `tree.lisp`; the audit's "49" was a substring count that
  also matched `container-params`. `press-strip` is at
  `src/wm/seat.lisp:129`, `click-focus` at `:101`, `send-focus` at `:223`.
- **Rule for the plan.** Regenerate the inventory when the slice starts, with a
  word-boundary match, and cite **symbols, not line numbers**: the numbers in
  this item, in the Dec-8 audit and in IMP-114 decayed twice in three days
  (SL-024 moved `wm.lisp` and added `container-p` sites).
