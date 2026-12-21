Decided in SL-004 design (inq-bindings; user assent 2026-12-04). Amends DEC-011's default root keymap; the amendment to DEC-011 itself is written at reconciliation.

New commands, one per direction because bindings cannot carry arguments yet (IMP-019), defined by a macro as the resize commands are: focus-left/right/up/down (DEC-027), move-left/right/up/down (DEC-024), split-left/right/up/down (set the insertion hint, DEC-025), group-left/right/up/down (DEC-026), cycle-root-rule (DEC-029).

Default root keymap, 34 bindings (corrected at SL-004 reconciliation; the text said 35, the table gives 34):

| keys | command |
|---|---|
| Super + arrow | focus-<direction> |
| Super+Shift + arrow | move-<direction> |
| Super+Alt + arrow | split-<direction> |
| Super+Alt+Shift + arrow | group-<direction> |
| Super+Ctrl + arrow | grow-<edge> (unchanged) |
| Super+Ctrl+Shift + arrow | shrink-<edge> (unchanged) |
| Super+Next, Super+Prior | focus-next, focus-previous (tree order; the way to reach a hidden tab) |
| Super+Shift+Next, Super+Shift+Prior | swap-next, swap-previous |
| Super+w | cycle-rule (unchanged) |
| Super+Shift+w | cycle-root-rule |
| Super+Return, Super+Tab, Super+Shift+q, Super+Shift+Return | spawn-terminal, focus-last, close-window, promote (unchanged) |

Super+Left/Right no longer mean focus-previous/next, and Super+Shift+Left/Right no longer mean swap-previous/next.

User on the modifier scheme: 'they'll do for now'. Bindings are cheap to change.

Agent's reading, stated to the user: the reply 'A' to the tree-order question was taken as option A as written, Page Down / Page Up for focus with Shift for swap, so swap stays bound.



Note 2026-12-05 (SL-008 reconcile, RV-041 F-8; user reply "agreed"): amended (DEC-080): the default root keymap gains Super+i select-parent and Super+Shift+i select-child.


Amended 2026-12-19 (SL-041 reconcile, user agreed; DEC-362): the Super+Alt+arrow family is `reach-<side>`, directional focus that can also land on an inactive tab or a minimised bar. `split-<side>` is in `split-mode` (Super+s), not on the root keymap.



## Amended 2026-12-22 (SL-046 reconcile, RV-279 F-6; user reply "yes")

The default root keymap gains `join-<side>`, on Super+Shift+Alt+arrow and on Super+Ctrl+arrow (DEC-412).
