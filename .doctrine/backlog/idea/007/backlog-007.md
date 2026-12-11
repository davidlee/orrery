# IDE-007: Selection extension: grow the container selection across neighbouring windows by direction; set-rule groups it

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Split from IDE-004 (user, 2026-12-05); follows IMP-047.

Extend the selection across adjacent siblings by direction. Choosing a rule
groups the selected run. A sibling can be a window or a whole container.

## Reading, 2026-12-07 (author–assistant discussion)

The gesture: a selection mode; arrows extend a **span**; a rule letter commits
it. `→ → → h` collects the focused window and the three siblings after it into
a `share-h` container.

### The span is an authoring gesture, not a verb subject

Nothing downstream learns about sets. The span is a range of contiguous
siblings at one level, named by child identity:

    (container, first child, last child)     inclusive

In the span mode the arrow is `extend`, not `move` — a different verb in a
different mode, which is the precedent already set by arrows meaning grow in
`resize-mode` and rotate in `shape-mode`. No shipped command changes meaning.

Commit materialises the run into a container and then selects that container,
after which `move-*`, `swap-*`, `rotate`, `mirror`, `equalise` and
`detach-window` act on the span
through the ordinary selection machinery (DEC-073, IMP-076). That is what keeps
`move` from becoming polymorphic: the span becomes a container *before* it
moves.

`group-children` gives the new container the summed weight of its members and
keeps their weights inside (`src/model/tree.lisp`). The grouping probe below
checks how far the existing edit can serve the span.

### Decisions

1. The anchor is the focused window, and focus does not follow the extent. The
   far end is what the user watches; the anchor is what keeps input. Focus is
   also what `tabbed` and `overlay` read to choose their visible child, so
   moving focus mid-gesture would change what the container shows under the
   span.
2. Arrows extend in **sibling order**, not plan space. The two coincide under
   `share-*` and diverge under `master-stack`; sibling order is the order that
   makes a run committable without moving anything.
3. Extension stops at the container edge. Climbing is `select-parent`'s job:
   `select-parent` raises the selection to the focused window's parent container
   and the span then extends over *that* container's peers. One level per climb;
   a span never straddles two levels.
4. The span is transient. It inherits the selection's window, tree and focus
   history checks (`selection-level`, `src/model/selection.lisp`). Any change to
   those ends the gesture.
5. Refuse inside a rule that shows one child. `overlay` and `tabbed` draw one
   child at a time, so a span inside them is unseeable and its union outline
   degenerates to the container's own rect. Tab ticks are IDE-001.
6. A span below two members commits nothing: `group-children` resets a lone
   member's weight to 1, so a one-child wrap is not geometry-preserving.

### First cut

One mode, extend with arrows, commit with a rule letter, raise the selection,
plus a union-rect outline. `selection-outline` frames one container entry today
(`src/model/chrome.lisp`). A union rect is the cheapest extension and reads
better than four per-window frames.

Not in the first cut: non-contiguous selection (a set is a different feature —
IDE-002's marks), spans across levels, spans inside `overlay`/`tabbed`, and any
`*-selection-*` verb family.

### Risks

- **Chrome before feedback.** Without an outline of the span the gesture is
  blind. The union rect is small, but it is a chrome item, not a tree edit.
- **The occurrence layer.** The proposed first cut below takes its siblings
  from the tiled tree.
- **POL-002** grows a row for the new mode.

See RFC-002 § Update 2026-12-07, and RFC-001 (a span is a projection edit).

## Prototype planning handoff, 2026-12-11

- Use SL-027's `(accordion () a (tabbed () b c) d)` with history `(a c)` as the
  main witness. Anchor at `a`, extend down once, and commit `share-v`.
  The preview covers `a` and the folded tab strip. The new group contains `a`
  and the entire tabbed subtree, `d` stays outside it, and focus stays on `a`.
  The ordinary outline then selects the group the edit stored.
- In an SBCL probe, `tree-group` already handled a direct sibling container
  as a member or anchor despite its window-only docstring. It kept the same
  tabbed subtree, including its rule parameters, and preserved sibling weights
  inside the new group. Reuse that path and pin the direct-sibling case. Same-rule
  wrapping can change client rectangles when nested gaps differ, so verify
  membership, order and weights separately from how the result reads on screen.
- Try a dedicated sticky mode in tiled `share-*` and accordion layouts. Keep
  focus fixed, step the extent in sibling order without wrapping, and clear the
  preview on cancel or when the tree or focus history changes. The existing
  `rect-outline` can draw the preview from shown geometry. For a folded member,
  use its placed strip because its container entry is hidden. Select the actual
  committed container through `edit-through-seat-selection` so the outline
  refers to the tree after ID stamping and normalisation.
- IMP-047 is resolved. IMP-058 is recorded as soft sequencing. A prototype can
  use the existing tree and history checks for its transient range. IMP-138
  tracks the related behavior of the existing one-shot `group-*` commands.
  This spike tests the explicit span gesture. Any reuse of its edit in those
  commands can be decided after the trial.

Review the sketch before building. For promotion review, bring a command test
for the folded-sibling witness, a cancellation or stale-span check, and a live
look at the preview before and after commit.
