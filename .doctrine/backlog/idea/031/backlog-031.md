# IDE-031: Picker selects containers: highlight, Enter selects, Shift+Up/Down grows the run

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From IMP-139's tree picker (`~/.config/orrery/noctalia/picker/pick.luau`,
`tree` kind). Proposed by the user on 2026-12-13. Captured only, not built.

**The idea.** In the tree picker, a container row can become orrery's
selection. Highlighting the container shows it on screen. Enter makes the
selection around it. Shift+Up and Shift+Down grow or shrink a run of its
siblings, as selection-mode's span does (SL-028).

**What exists (evidence).** The control socket already serves `focus-window
@id`, `select-parent`, `span-forward` and `span-backward`. A seat's selection
is relative to its focus: a window, a number of levels above it, and an extent
over siblings (`src/model/selection.lisp`). No command selects a container by
id.

**Possible today, in the plugin alone:**

1. Shift+Up/Down on a container row marks a run of sibling rows in the panel.
   Nothing reaches orrery until step 2.
2. Enter runs a chain of commands: focus a window inside the container (the
   focused window if it is inside, else the first), then `select-parent`
   once per level between that window and the container, then
   `span-forward`/`span-backward` once per extra sibling.

Costs: the focus moves, as it does for `select-parent` from the keyboard.
Enter on a container stops toggling it (Left/Right and Shift+Left/Right
still fold). The command chain is fragile.

**Needs API work:**

- A live preview while the cursor moves: a temporary highlight of a container
  by id that does not touch focus or selection. Doing it by focusing and
  selecting on every move can't be undone on cancel, because the panel can't
  capture Escape.
- `select-container @id [extent]`, one command in place of the chain. It
  follows from IMP-058 (the selection names its container by id).
