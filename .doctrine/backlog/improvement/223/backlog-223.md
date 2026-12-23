# IMP-223: Hide and show a context's embeds: the host shows only its own windows until shown again

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Asked for by the user, 2026-12-23 (they chose: hide the embeds in the current
context; toggling again brings them back).

## Want

A toggle on the current context: its embed leaves leave the layout, the
host's own windows take the space, and a second press puts them back, at
their old place and weight.

## Proposed shape

- **No new commands:** `embeds` as a fourth tier name for `show-tier`,
  `hide-tier` and `toggle-show-tier` (`src/commands/tiers.lisp`), beside
  `floats`, `pinned` and `pad`. Bind `toggle-show-tier embeds`.
- **State:** a flag per context, as each context owns its floats' flag
  (`DEC-317`). It persists across restart with the context.
- **Layout:** a hidden embed is left out of the plan as a minimised item is,
  so its siblings share its space; the tree keeps the leaf, so showing it
  again needs no stored position.
- **Focus:** a window that has the keyboard inside a hidden embed gives it
  up, as `hide-tier` does for a tier's windows.

## To settle

*Ruled by the user, 2026-12-23:* a separate per-context flag, not
minimising. Minimising one embed by itself is its own feature, `IMP-224`;
the two must not interfere: showing the embeds again leaves a minimised one
minimised.

1. A container left with nothing shown: `ISS-068` (a tab group or overlay
   whose only open content is an embed counts as minimised) is the same
   question.
2. Commands while hidden: `IMP-222`'s descend has no embed to pick; join
   (`IMP-210`) passes the leaf.
3. The tree picker (`ISS-073`) marks a hidden embed as it marks a minimised
   item.

## Relations

`IDE-024`, `SL-043` (embeds prototype), `SL-035` (tiers), `ISS-068`,
`IMP-222`, `ISS-073`, `IMP-224`.
