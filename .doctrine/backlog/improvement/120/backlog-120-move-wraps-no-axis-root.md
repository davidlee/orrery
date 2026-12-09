
Promotion candidate from a config prototype (RFC-004 T9, the tail of `move`).

**What was tried, live, 2026-12-09.** In the user's config, `move-then-tail`
runs `*move-tail*` with `move`'s stop (ISS-029). The tail acts on
`(:inadmissible :no-axis RULE)`: it takes the focused window out of the tree
and puts it beside the whole of it in a new root (share-h for left and right,
share-v for up and down). In a master-stack root, moving a stack window
outwards gives `(share-h (master-stack m s1) s2)`.

**The user's verdict:** "an improvement over the default behaviour". An earlier
tail that carried the window to the next context was rejected: a dedicated
binding already does that.

**This contradicts DEC-175** (user, 2026-12-07), which refuses exactly this
wrap because two presses dissolve a master-stack root into a plain row: after
the wrap, the next stack window moved the same way climbs into the share-h and
the master-stack collapses (confirmed against the model:
`(share-h (master-stack m s1) s2)`, then `s1` right, gives `(share-h m s1 s2)`).
Promotion therefore needs DEC-175 revisited, not worked round. Whether the
second press was tried live, and how it felt, is not recorded yet.

**Status of this item:** a statement of what was learned and of a candidate
path. It is not a decision that the default should change.

**Gaps the prototype marks** (each an internal reach in the config):

- no exported wrap that accepts an override of a named constraint
  (`wrap-root` checks `wrap-constraint` itself);
- no exported way to edit the focused window's tree
  (`orrery.commands::edit-focused-window`);
- the prototype moves the focused window, where `move` moves the selected
  item, and does not re-seat the selection.

**Open design question** (RFC-004 T9, dispute 4): should master-stack answer
this move itself through its `:step` handler, should `tree-move` take an
override, or should the tail stay a config-side list? The first is the
"middle", the last is the "tail".
