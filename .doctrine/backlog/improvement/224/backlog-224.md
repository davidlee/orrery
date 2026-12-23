# IMP-224: Minimise an embed as a whole: double-click its bar, or the minimise command with it selected

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Asked for by the user, 2026-12-23, as one of two features (the other,
hiding every embed of a context, is `IMP-223`).

## Want

An embed shrinks to its bar in the host, as a window or container does, by
the same gestures: double-click its title bar, or `minimise` with the embed
selected. Restoring it works as for any minimised item.

## What exists [read]

- The model already folds an embed: `minimise-item` on the home's tree, from
  the host's cell, marks the leaf's child minimised in the host, and opening
  any of its windows unfolds it there
  (`t/embeds.lisp`, `an-embed-folded-in-its-host-opens-there-and-not-at-home`).
- An embed's bar is captioned with its home's name (`item-caption`,
  `src/wm/embeds.lisp`).
- A double-click on a bar minimises the press's subject (`finish-click`,
  `src/wm/seat.lisp`).

## To check [not verified]

1. Whether an embed in a host whose rule draws no bars (e.g. `share-h`) has
   a bar to double-click; if not, where the gesture lives.
2. Whether the press subject of an embed's bar is the embed (then the
   double-click may already work), or a window inside it.
3. Whether `minimise` can reach the embed: what selecting "the embed" means
   when the focus is in its home's tree (`rfc-003-command-targets.md`: "with
   the leaf selected").

Possibly mostly wiring and a test or two; try it live first.

## Relations

`IDE-024`, `SL-043` (embeds prototype), `SL-036` (minimising), `IMP-223`.

## Outcome, 2026-12-23

Checks above, answered [read, tested]:

1. An embed always has a name bar, even in a host that draws none
   (`ordinary-title-request`, `src/model/plan.lisp`).
2. Its press subject is the embedded root, a container. DEC-344 excluded
   container bars and tabs from double-click (`bar-press-regions`,
   `src/model/chrome.lisp`), so the gesture did nothing.
3. The keyboard path already worked: `select-parent` from a window in the
   embed selects the embed, and `minimise` folds the host's leaf.

The user ruled (DEC-433) that every bar naming an item takes double-click
and click-to-restore: a container's own title and each tab, as a window's
title does. Folded strips stay excluded. The fix: a press region is a title
unless its bar is a strip.

Tests: `t/embeds.lisp` (double-click folds the embed and one click restores
it; `minimise` with the embed selected folds it), `t/seat.lisp` (a
container's open title; a tab now minimises), `t/chrome.lisp` (which press
regions are titles).
