# IMP-003: Contexts: named task workspaces, windows attachable to several

argen's central idea: named *contexts* replace numbered workspaces/tags, one
per task, fuzzy-searchable by name, global across outputs. A window can be
attached to several contexts so shared tools (mail, chat) appear without
switching away.

Reference: `~/.local/src/argen` (`Context.zig`, `ContextWindow.zig`,
`ContextOutput.zig`, README "Concept"). Likely the first slice that needs a
real design: window membership, per-context layout state, visibility
(`show`/`hide`), focus history.

The PRD (not yet written) should define the requirement this delivers.
