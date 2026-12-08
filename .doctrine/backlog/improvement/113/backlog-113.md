# IMP-113: Commands resolve the cell that shows their window: classify the current-cell sites

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-08 from the RFC-003 interrogation (its Outcome section). The
first step toward pads, pinned windows and tiled composition, and it changes
no behaviour.

## Why

`current-cell` (35 source sites, most in `src/commands/commands.lisp`) answers
three questions at once:

| meaning | examples |
|---|---|
| what is shown | `render`, hit testing, the selection outline |
| what a command acts on | split, move, toggle floating, close |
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

Proposed rule for the acted-on sites (RFC-003 Outcome, not yet confirmed site
by site): a command on a window acts on the cell that holds it; a command
about tiles acts on the current context; a new window with no rule lands in
the current context.

Evidence: RFC-003's identity audit §5 lists the sites that infer a structure
from "the current cell".
