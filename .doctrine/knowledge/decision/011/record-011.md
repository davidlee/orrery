Decided in SL-002 design (inq-actions, option B; user assent 2026-12-03).

Default root keymap:
- Super+Return -> spawn-terminal (wraps spawn; foot). Proves dispatch for a command that touches no WM state.
- Super+Tab -> focus-last (named focus-previous in SL-002): focus the second entry of the seat's MRU history (DEC-008). Proves *seat*, MRU history and a manage-only request (focus_window) run from a press (DEC-009). IMP-006's switcher later takes the key over.
- Super+Shift+Q -> close-window: river_window_v1.close on the seat's focused window; no-op without focus. Proves a manage-only request plus the closed -> reap -> MRU fallback path (DEC-008).

Replaces focus-next from the slice scope. No new decisions: a client may ignore or delay close.

Settled by DEC-012 (was open as inq-key-syntax: which keysym river matches when a binding includes Shift): Shift+letter is normalised to the base keysym.

Rejected: spawn + focus-previous only (A) - leaves the close/reap/fallback path unexercised; spawn only (C) - never shows a command changing WM state.

Amended (SL-003, 2026-12-04): the default root keymap grows to 17 bindings (src/commands/commands.lisp): spawn-terminal (Super+Return), focus-last (Super+Tab), close-window (Super+Shift+q), focus-next / focus-previous (Super+Right / Super+Left, tree order, wrapping), swap-next / swap-previous (Super+Shift+Right / Super+Shift+Left), promote (Super+Shift+Return), cycle-rule (Super+w), grow-left/right/up/down (Super+Ctrl+arrow) and shrink-left/right/up/down (Super+Ctrl+Shift+arrow). focus-previous now names the tree-order previous window; the MRU command is focus-last.


Amended (SL-004, 2026-12-04; DEC-030): the default root keymap has 34 bindings (src/commands/commands.lisp): Super+arrow focus-<direction>; Super+Shift+arrow move-<direction>; Super+Alt+arrow split-<direction>; Super+Alt+Shift+arrow group-<direction>; Super+Ctrl+arrow grow-<edge> and Super+Ctrl+Shift+arrow shrink-<edge> (unchanged); Super+Next / Super+Prior focus-next / focus-previous (tree order); Super+Shift+Next / Super+Shift+Prior swap-next / swap-previous; Super+w cycle-rule; Super+Shift+w cycle-root-rule; Super+Return spawn-terminal, Super+Tab focus-last, Super+Shift+q close-window, Super+Shift+Return promote (unchanged). Super+Left/Right and Super+Shift+Left/Right no longer mean tree-order focus and swap.



Note 2026-12-05 (SL-008 reconcile, RV-041 F-8; user reply "agreed"): amended (DEC-080): the default root keymap gains Super+i select-parent and Super+Shift+i select-child.



Note 2026-12-07 (SL-012 reconcile, RV-064 F-9; user reply "agreed"): the default root keymap has 54 bindings (src/commands/commands.lisp at b7f8b24e). SL-012 added Super+MouseLeft drag-swap, Super+MouseRight drag-resize and Super+Shift+Tab swap-last (DEC-125, kept at VH-1). The other bindings added since DEC-080 came from other slices (e.g. SL-013: Super+f toggle-fullscreen, Super+m toggle-maximized); the keymap source is authoritative for the full list.



Note 2026-12-07 (SL-010 reconcile, RV-046 F-4; user reply "agreed"; discharges CHR-018): SL-010 (DEC-103) gave Super+Prior / Super+Next to previous-context / next-context, Super+Shift+Prior / Super+Shift+Next to move-to-previous-context / move-to-next-context, and Super+Ctrl+Prior / Super+Ctrl+Next to attach-to-previous-context / attach-to-next-context. focus-next / focus-previous moved to Super+n / Super+p, and swap-next / swap-previous to Super+Shift+n / Super+Shift+p (932aa28a). The keymap source is authoritative for the full list.

## Note (2026-12-08, SL-019 reconcile, REV-024; user reply "approved")

`shape-mode` binds `period` and `comma` to `adjust-left-max` +1 and −1 (master one column rightwards or leftwards).


Amended 2026-12-19 (SL-041 reconcile, user agreed; DEC-362): the Super+Alt+arrow family is `reach-<side>`, directional focus that can also land on an inactive tab or a minimised bar. `split-<side>` is in `split-mode` (Super+s), not on the root keymap.
