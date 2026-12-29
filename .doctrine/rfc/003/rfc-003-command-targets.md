# RFC-003: what each command acts on

Drafted 2026-12-17 by an agent from `src/commands/` and `src/wm/`, for
`IMP-093` (floating containers) and `IDE-024` (embeds, §2.7). **Today** is read
from the code, not run. On 2026-12-17 the user accepted the recommendations
below except R2 and R6, then settled those two another way. The rule is taken as accepted with them,
since R5 depends on it. The table's other rows follow from the rule and have not
been ruled on one by one.
Functions are cited by name, since `SL-036` is moving line numbers.

## Where the focused window can be

| Case | The window is | Exists today |
|---|---|---|
| **tile** | in the cell's tiled tree | yes |
| **float** | a floating entry of its own | yes |
| **in a floating container** | in the tree of a floating entry | no, `IMP-093` |
| **in an embed** | in its home's tree, shown through a leaf of the host's | no, `IDE-024` |

The last two share a shape: an **inner tree**, placed by something outside it.

```
floating container    entry + box   -> inner tree   same cell, same plan
embed                 leaf in host  -> inner tree   home's cell, host's plan
```

## The rule

1. **A command that edits a tree edits the innermost tree holding the focus.**
2. **Selecting past the root of an inner tree selects the thing as placed.**
   For a floating container that is its box; for an embed, its leaf in the
   host. `select-parent` gets there and `select-child` comes back.
3. **With the placed thing selected, a command that arranges a container's
   children acts inside, and one that places an item acts outside.** This is
   how an ordinary nested container behaves: `cycle-rule` changes what is in
   it, `move` changes where it is. So `cycle-rule` edits the inner tree, while
   `move` and `grow` change the box, or the leaf among its siblings.
4. **A question about the picture reads the plan that shows the window.** For an
   embed that is the host's plan. For the other cases it is the cell's own.

Rows below marked **R**n are ruled on under "Rulings".

## The table

Grouped by the function the commands share, since that is where the change goes.

| Commands | Shared function | Float, today | In a floating container, proposed | In an embed, proposed |
|---|---|---|---|---|
| `select-parent`, `select-child`, `span-*`, `start-span`, `cancel-span` | `change-selection` | nothing | inner tree, then the whole float | inner tree, then the leaf in the host |
| `focus-*-sibling` | `focus-sibling` | nothing | inner tree | inner tree; with the leaf selected, its siblings in the host |
| `swap-next`, `swap-previous`, `promote`, `demote` | `edit-selected-item` | nothing | inner tree; nothing with the whole float selected | home's tree; with the leaf selected, the host's |
| `rotate-*`, `mirror`, `equalise`, `adjust-left-max`, `cycle-rule`, `set-rule`, `group-span` | `edit-selected-container`, `edit-target-container` | nothing | inner tree | home's tree |
| `unwrap` | `edit-through-seat-selection` | nothing | inner tree; refused on its root, as on a cell's | home's tree; refused on the target |
| `cycle-root-rule` | `edit-target-container` with `:root` | the tiled root | the tiled root, unchanged | the host's tiled root, unchanged |
| `move-left/right/up/down` | `move` | moves the box | inner tree, and no further than its edge; the box with the whole float selected | home's tree; at the target's edge, attaches in the host (§2.7) |
| `grow-*`, `shrink-*` | `move-edge` | resizes the box | an inner edge resizes the children, an outer edge the box | an inner edge changes the home's weights, an outer edge the host's |
| `cycle-column-width` | `edit-focused-window` | nothing | nothing: a scrolling strip needs a cell's root | the host's column that holds the leaf |
| `group-left/right/up/down` | `group` | nothing | inner tree; between floats, **R1** | inner tree; across the boundary, refused at first |
| `split-*` and new windows | `set-hint`, `entry-position` | a new window floats beside it; after `split-*`, it joins the float's box (**R2**) | inner tree, beside the focus (**R2**) | home's tree, beside the focus (**R2**) |
| `focus-left/right/up/down` | `neighbour-on` | nearest float | nearest window in any float, crossing the container's edge | nearest tile in the host's plan, crossing the boundary |
| `focus-next`, `focus-previous` | `focus-in-layer-order` | floats, in stored order | the same, each container's windows in tree order | the host's order, the embed's windows in place |
| `focus-last`, `switch-window`, `switch-*`, `focus-other-layer`, `focus-window`, `raise-or-run` | `switch-occurrences`, `take-focus` | work | unchanged | work once a window in an embed counts as shown |
| `swap-last` | `edit-focused-window` | nothing unless both are tiles | only within one tree | only within one tree |
| `toggle-floating` | `toggle-floating-in-context` | tiles it | whole float selected: tiles it as a group. One window: **R3** | **R4** |
| `toggle-fullscreen`, `toggle-maximized` | `toggle-zoom` | the output, or the usable area | the same, not the container's box | the same; the mark is on the home's occurrence, so it shows there too |
| Minimise commands (`SL-036`) | `minimise-item` | folds to its title | inner tree; the whole float folds to one bar | as zoom; with the leaf selected, the leaf folds |
| `close-window` | `selected-run-windows` | closes it | closes the selection, the whole float included | closes the selection; with the leaf selected, **R5** |
| `detach-window`, `move-window`, `move-to-*-context`, `carry-to-*-context` | `detach-from-context`, `move-to-context`, `move-items-to-context` | act on its context | the same; a whole float arrives floating | **R5** |
| `pin`, `send-to-pad` | `send-to-overlay` | move the focused window | move the selection, so a whole float makes a grouped pad | **R5** |
| `attach-window`, `attach-to-*-context` | `attach-to-context` | attaches it | unchanged | unchanged |
| `drag-under-pointer` | `site-drag`, `:swap` | moves the box | swaps within the container; moves the box by its tab bar, or with the whole float selected (**R6**) | places and swaps in the home; across the boundary places, by `RFC-003` §2.7 as added to 2026-12-20, and refuses a swap |
| `drag-resize` | `site-drag`, `:resize` | resizes the box | an inner edge resizes the children, an outer edge the box | as `grow`, by whose edge it is |

**Not affected**, because they name a context, a tier or the session and not a
place in a tree: `switch-context`, `previous-context`, `next-context`,
`last-context`, `rename-context`, `prompt-rename-context`, `swap-context-*`,
`attach-orphans`, `pick-orphan`, `pick-command`, `show-tier`, `hide-tier`,
`toggle-show-*`, `show-pad`, `hide-pad`, `toggle-pinned-focus`,
`set-window-attributes`, `leave-keymap`, `exit-session` and the shell commands.
`unpin` is `move-window` from the pinned context and follows that row.
`close-context` is affected only through §2.7's open question about closing a
home that something embeds.

## Rulings

Agreed by the user on 2026-12-17: R1 to R7. None is open.

- **R1. Does `group-*` between two floats make a floating container?** Today it
  does nothing. The other way to make one is to float a selected container.
  *Agreed:* yes, in a box that covers both.
- **R2. Where does a new window go when the focus is in an inner tree?**
  *Agreed:* it follows the focus, opening beside the focused window in the tree
  that holds it: the floating container's, or the embed target's in its home.
  With the focus on a tile or a plain float it joins the tiles, as now.
  *Amended by the user, 2026-12-18:* a plain float that `split-*` was used on takes
  the next window into its box, the two becoming a floating container. Two
  consequences are accepted: a window opened while a floating container in a
  pad has the focus joins that pad, and one opened in an embed belongs to the
  home only, so removing the embed takes it out of the host's view.
  *Amended by the user, 2026-12-20 (`IMP-204`):* with the focus on a plain float,
  a new window opens as a float of its own, not a tile, and a paste goes where a new window
  would. "The focus" is the one in the current context: with the keyboard in a pad or on a
  pin, a new window or a paste still goes to the context beneath, by the window last focused
  there. This replaces the first consequence accepted on 2026-12-18, that a window opened
  from a pad's floating container joins the pad.
  *Amended by the user, 2026-12-29 (`IMP-265`):* that consequence is restored. With the
  keyboard in a pad or on a pin, a new window or a paste joins the floating container there
  that has the focus, or the plain float there that `split-*` was used on. From a plain
  float there with no split, it still goes to the context beneath.
- **R3. `toggle-floating` on one window of a floating container.** It pops out
  as a float of its own, or it becomes a tile.
  *Agreed:* becomes a tile. The command keeps its meaning of crossing
  between floating and tiled; popping out would be a second command.
- **R4. `toggle-floating` on a window in an embed.** Floating it in its home
  would make it vanish here, since an embed shows no floats.
  *Agreed:* attach it to the host as a float, as crossing the boundary
  attaches. The host's own float therefore wins as its own tile does (§2.7).
- **R5. Commands that remove or close, in an embed.** By "the home owns what is
  shown", detaching, moving, pinning or closing one window acts on the home,
  so a window can leave a context that is not on screen.
  *Agreed:* accept that for one window. With the leaf selected, detach
  removes the leaf alone, and close is refused, since it would close every
  window of a container that lives elsewhere.
- **R6. Dragging in a floating container.**
  *Agreed:* dragging a window swaps it with the window it is dropped on, as
  tiles do. Dragging the container's tab bar moves the whole float, and so does
  dragging any window while the whole float is selected, which a container
  without a tab bar needs. A drag starts only from a window today, so dragging
  by the tab bar is new work and can follow the other two.
  *Superseded 2026-12-20:* RFC-007 and SL-040. A drag on a window moves the whole
  float; a drag on its title or tab places that window alone, and Alt swaps.
- **R7. A floating container left with one window.** It becomes a plain float,
  as `normalise` would make it, or stays a container.
  *Agreed:* becomes a plain float and keeps the box. An embed's target is
  different: it must not dissolve (§2.7).

## What the table says about the work

- **Floating containers need one new answer:** which tree holds the focus. The
  tree rows go through `change-selection`, `focus-sibling`,
  `edit-through-seat-selection`, `edit-focused-window` and
  `edit-target-container`, so the answer belongs beneath those, once. The
  `float-focused-p` guards then go, rather than gaining a third case.
- **Embeds need that and a second one:** which plan shows the window.
- **Selection is the hinge.** Point 2 of the rule lets a selection climb from an
  inner tree to what places it, so a lineage can span two trees, each level
  knowing which tree it is stored in. If that holds, floating containers and
  embeds share it. It is untested, and the first thing a prototype should try.
