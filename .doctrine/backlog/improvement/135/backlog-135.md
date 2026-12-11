# IMP-135: Reach a visible container strip with directional focus

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

For an accordion containing a nested layout and a window, focus the window
so the nested layout folds. Its strip remains visible and a press expands it.
Directional focus can only choose shown window entries. The strip's subject
is a container, so none of its hidden windows can carry that entry.

The narrow reading (a folded accordion child) is one case of a general one,
which is why the title changed (2026-12-11): any container whose visible form is
a strip or a tab bar has the same gap — a nested `share-v`, a nested accordion,
a `tabbed` group. Reproduced against `plan-neighbour`, the accordion below
holding `a` open and the container folded between `a` and `d`:

    (accordion () a (tabbed () b c) d)     -> down from a is d
    (accordion () a (accordion () b c) d)  -> down from a is d
    (accordion () a (share-v () b c) d)    -> down from a is d

Items are `a` and `d` only, so focus does not enter the fold — it steps over it
to whatever window lies beyond, and where nothing lies beyond it does nothing.
Up is the same gap read the other way. `move` is not affected: it steps the
tree, which names the container, and lands `a` inside it.

**Decided (user ruling, 2026-12-11):** direction onto a strip does what a press
on the strip does. That makes the answer already written down: chrome's
`bar-activation` (`src/model/chrome.lisp`) resolves a bar whose subject is a
container to `(active-window subject plan)` — "a container's active window
through PLAN's own actives" — and `press-strip` (`src/wm/seat.lisp`) focuses it
through `click-focus`. So the picker must read a visible container strip as an
item standing for that same window, and nothing new is decided about which
descendant to activate. `DEC-027` still applies: the strip's entry must stay
distinct from a hidden overlay child's.

What remains is the picker: `plan-item-rects` and `plan-neighbour`
(`src/model/neighbour.lisp`) hold windows only, so the change reaches the plan's
item inventory, its per-layer filter and the entry the answer is addressed by.
A witness should use a folded container beside an open window, and cover
traversal in both directions. SL-024's delivered strip press is recorded in
RV-113 F-9.

## Confirmed live (2026-12-11)

This is the item the user is hitting. The press is `Super+Down` = `focus-down`
(`*root-keymap*`, `src/commands/commands.lisp:1021`), not the move keys. So the
symptom "move down and it goes nah and picks another frame" belongs here, and
ISS-036 (the `tree-move` half) does not touch it.

Real layout, `(show-tree)` from the session: the root `share-v` holds a
`share-h`, a six-tab `tabbed`, and an `accordion` whose children are a window, a
`share-v` of two windows, and a nested `accordion` of one. Witnesses worth
using, all readable from that shape: focus down from the accordion's open child
with the `share-v` folded below it, and focus down from the big tab group into
the accordion.

## Resolved (SL-027, 2026-12-11)

Delivered as a prototype run: `plan-item-rects` gains one entry per placed bar
that is a `:strip` whose subject is a container, addressed by the window
`bar-activation` would focus — `folded-container-rects` in `src/model/chrome.lisp`,
read by `plan-neighbour` behind `:into-folds`. Decision: DEC-250.

The steering witness is the discriminating one: at history `(a c)` in
`(accordion () a (tabbed () b c) d)`, down from `a` lands on `c` — the window a
press on the strip focuses — in three shapes (tabbed, nested accordion, share-v)
and both directions. Choosing the fold's first descendant fails that test.

Kept out of this item, and recorded instead:

- **Grouping still steps over the fold**, pulling the sibling window out of it
  (`(a c)`: `a` groups with `d`). The correct answer is to move the container as
  a unit, which needs `tree-group` to take containers — IMP-138.
- **The diagonal fallback is untouched.** A direction out of the last child of a
  container still lands on the nearest centre past it, in another column, rather
  than doing nothing. Reproduced live: down from a tab group that is the
  accordion's last child exits to a window in another column; with a sibling
  window below it, it moves there. Ruled on and kept (DEC-250), because the back
  to where focus was is one chord away (`Super+Tab`, `switch-window`).
- **Direction onto a tab bar** is not this item: a press on a tab does nothing
  (IMP-067), so direction must not act where a press does not.
