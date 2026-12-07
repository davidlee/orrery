# IDE-007: Selection extension: grow the container selection across neighbouring windows by direction; set-rule groups it

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Split from IDE-004 (user, 2026-12-05); follows IMP-047.

Extend the container selection across neighbouring windows by direction.
Setting a rule on an extended selection groups it: `tree-group` (DEC-026)
takes the extra windows as OTHERS.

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

Commit materialises the run into a container and then raises the selection onto
it (level 1, the container holding the focused window), after which `move-*`,
`swap-*`, `rotate`, `mirror`, `equalise` and `detach-window` act on the span
through the ordinary selection machinery (DEC-073, IMP-076). That is what keeps
`move` from becoming polymorphic: the span becomes a container *before* it
moves.

Two properties make materialisation cheap rather than hacky:

- `group-children` gives the new container the summed weight of its members and
  leaves their weights alone inside (`src/model/tree.lisp:383`); `share` splits
  by weight with no normalisation (`src/model/builtin-rules.lisp:10`). Wrapping
  a run in a container of the same rule is therefore **geometrically
  identical** — the tree gains a container, the screen does not change.
- `tree-group` already takes an anchor plus members, so commit is one call, not
  a new edit.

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
4. The selection is one-shot — it applies only while its window, tree and focus
   history are unchanged (`selection-level`, `src/model/selection.lisp`) — so the
   span inherits that lifetime. Any edit or focus change outside the mode ends
   it.
5. Refuse inside a rule that shows one child. `overlay` and `tabbed` draw one
   child at a time, so a span inside them is unseeable and its union outline
   degenerates to the container's own rect. Tab ticks are IDE-001.
6. A span below two members commits nothing: `group-children` resets a lone
   member's weight to 1, so a one-child wrap is not geometry-preserving.

### First cut

One mode, extend with arrows, commit with a rule letter, raise the selection,
plus a union-rect outline. `selection-outline` frames one container entry today
(`src/model/chrome.lisp:453`); a union rect is the cheapest extension and reads
better than four per-window frames.

Not in the first cut: non-contiguous selection (a set is a different feature —
IDE-002's marks), spans across levels, spans inside `overlay`/`tabbed`, and any
`*-selection-*` verb family.

### Risks

- **Chrome before feedback.** Without an outline of the span the gesture is
  blind. The union rect is small, but it is a chrome item, not a tree edit.
- **The occurrence layer.** SL-016 adds floating occurrences, so "siblings at
  one level" and "the container holding the focused window" both need to say
  which layer they mean. Land this after SL-016 settles DEC-100's revision, or
  decide the tile-only reading explicitly.
- **POL-002** grows a row for the new mode.

See RFC-002 § Update 2026-12-07, and RFC-001 (a span is a projection edit).
