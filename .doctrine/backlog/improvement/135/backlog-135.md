# IMP-135: Reach folded accordion containers with directional focus

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

For an accordion containing a nested layout and a window, focus the window
so the nested layout folds. Its strip remains visible and a press expands it.
Directional focus can only choose shown window entries. The strip's subject
is a container, so none of its hidden windows can carry that entry.

Decide whether directional focus should reach a visible container strip and,
if so, which descendant it should activate. Account for DEC-027 and keep the
path through the visible strip distinct from a hidden overlay child. A witness
should use a folded container beside an open window, and cover traversal in
both directions. SL-024's delivered strip press is recorded in RV-113 F-9.
