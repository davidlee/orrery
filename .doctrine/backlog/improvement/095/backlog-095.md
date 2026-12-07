# IMP-095: Reorder contexts: move the current context up or down the sequence

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Outcome

- `swap-contexts` (`src/wm/context.lisp`) exchanges two contexts' ordinals,
  then tidies. The ordinal is no longer read-only; this is its only writer.
- Commands `swap-context-next` / `swap-context-previous`
  (`src/commands/commands.lisp`) move the current context one place. They step
  over the sequence minus the trailing blank context, so the trailing context
  never moves and nothing passes it; at either end they do nothing (no wrap).
  Swapping past the blank would otherwise be a visible no-op that mints a new
  trailing context.
- Bound to `Super+Ctrl+Next/Prior` (user's choice); `attach-to-next/previous-
  context` moved to `Super+Ctrl+Shift+Next/Prior`. README updated.
- Tests: `t/context.lisp` § Reordering the sequence.
