Directional focus's diagonal fallback can land on a window in another column (a direction with no strict candidate picks the nearest centre past the origin). The cheap answer to "get me back" already exists and nobody advertises it:

- `Super+Tab` = `switch-window`: it starts a pending switch at `(history-in (seat-history seat) (presented-cell))`, i.e. the presenting cell's previous window, and `*switcher-keymap*` has `:exit (:release "Super")`, so releasing the modifier commits that focus. Press and release, and you are back.
- `focus-last` (`src/commands/commands.lisp`) focuses `previous-window` = the second entry of the seat's per-cell focus history, with no mode. **No shipped key binds it** — `t/bindings.lisp` says so in a comment and binds it under a test key only.

Both are per cell: a bounce that crossed a cell would not come back this way. Cross-context MRU traversal is IMP-049 (post-v1).