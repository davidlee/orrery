`showing-cell (window)` answers from WM state, never from a stored plan and never from a search.

It reads the cells being presented — today `presented-cell` alone — and answers the one whose membership holds WINDOW, by `cell-holds-window-p` (`src/wm/cell.lisp:168`), which covers the tree and the floating list and is total within a cell. It answers NIL when no presented cell holds the window.

A search over every cell is foreclosed: one window may be a member of two contexts at once (`t/context.lisp:897`), so a search needs a tie-break rule that does not exist (ADR-005). Reading the stored plan is foreclosed by DEC-032 — the stored plan lags a drain of queued commands — and by the plan recording no cell (IMP-004's gap).

When several cells are presented (IMP-114's pinned layer and pad slot), the resolver answers the layer that actually shows the window: RFC-003 §2.4 rules that the higher layer wins when two shown layers hold the same window. The stack is IMP-114's state to supply; this slice fixes the contract and does not build it.

NIL means the command does nothing. The membership test belongs in one place — the resolver — and no site that asks it re-tests membership: each site that asks resolves once and stops on NIL. The stop is one `when` at the site, not a second test. Today the callers that can see NIL are those handed a window or item from outside the presented cell; `carry-item` (`src/commands/commands.lisp:817`) tests membership itself, on the presented cell, and uses the cell for nothing else, so it is a membership test and not an edit target, and it stays as it is.

For the sites acting on the focused window the resolver is nearly a no-op today, because `focused-window` (`src/commands/commands.lisp:30`) is itself the seat's focus in the presented cell. That is the intended shape: the resolver becomes load-bearing when a second context is shown, and nothing changes before then.

## Note, 2026-12-10 (SL-025 design review, RV-115)

The one-place sentence was read as placing the guard in a helper rather than at each asking site, which would have left the ten sites writing a different mechanism. Amended on the user's assent to say what SL-025's design implements: the test lives in the resolver, and each site that asks stops on NIL.