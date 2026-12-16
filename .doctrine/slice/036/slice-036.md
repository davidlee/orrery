# Minimise: shade, fold and shelve a window without detaching it

## User Impact

A window can be parked out of the layout while staying attached to its context.
The client is hidden; its bar is the handle, and pressing or focusing it brings
the window back to its slot and order.

One state, three renderings:

- **shade** — a floating window: its box collapses to bar height at its x/y;
- **fold** — a child of a vertically stacked parent: a horizontal bar in its
  slot, bar height tall, siblings take the height;
- **shelve** — a child of a horizontally arranged parent: a vertical bar in its
  slot (rotated −90°), bar thickness wide, siblings take the width.

One mechanism: a minimised child collapses along its parent rule's layout axis
to a bar perpendicular to that axis, keeping its slot in child order. A
container is a child of its parent, so it collapses the same way to one bar for
its active window. A `tabbed` or `overlay` container already has a bar: a
minimised child is a differentiated tab there. A rule with no axis falls back to
a folded strip over its slot.

Clients that ask to be minimised are honoured (`capabilities.minimize`). A
command detaches every minimised occurrence of the current context at once.

## Context

IMP-117 (minimise to its bar) and IMP-151 (shade a float in place) were discussed
as one UX model on 2026-12-15. This slice is the whole of both items' agreed
model.

The out-of-the-way verbs are distinct: a rule-derived fold (tabs, accordion),
minimise, detach (orphans the window, loses the slot), close. Detach is a
structural verb; minimise is a display verb. "Detach all minimised" empties the
shelf into orphans.

Agreed bones (2026-12-15):

- **State** — a per-occurrence mark on the child, alongside the zoom marks
  (DEC-154: marks belong to the occurrence). Persisted with the tree in
  restart-state (DEC-193).
- **Scope is the occurrence** — minimised in the context where parked, visible
  where attached; detach drops the mark with the occurrence; reattach and
  `move-window` land visible; minimising an orphan is impossible by construction.
- **Focus** — a hidden client never holds focus. The bar is the selectable unit;
  activating it (press, direction, explicit focus command) restores and focuses.
  Pure cycling (MRU) skips a minimised occurrence by default.
- **Client request** — `minimize_requested` marks the occurrence currently
  showing the window in the current context, and adoption can arrive already
  marked; do not propose dimensions to a hidden client. `capabilities.minimize`
  is advertised once honoured (DEC-156 amendment).
- **Drag** — a drag that starts on a shaded float's bar moves the bar for now
  (IMP-151 OQ-4).
- **Shelving** — settled: a vertical bar (rotated fold), not a separate tray or
  band. The bar's long direction is perpendicular to the collapsing axis.
- **Restore movement mode** — deferred to IMP-166 (prototype-driven): default
  movement skips a minimised occurrence; the restoring mode is tried in the
  config once the mark exists.
- **Vocabulary** — shade, fold and shelve are glossary entries in PRD-002,
  added when this slice reconciles.

## Scope & Objectives

- Extend the child marks vocabulary with the minimised mark; update persistence,
  plan evaluation and plan currency.
- Wire river's `hide` / `show`, advertise `capabilities.minimize`, and handle
  `minimize_requested` (before manage, and on an adopted shown window).
- Publish the minimised occurrence as a placement with its client hidden and a
  bar handle; render shade for floats, horizontal-bar fold on a vertical-axis
  rule, and vertical-bar shelve on a horizontal-axis rule. The vertical bar is
  the slice's new chrome primitive: rotated text in the painter and picture,
  bar geometry and press regions along the long axis.
- Commands: toggle minimise on the focused occurrence; detach every minimised
  occurrence of the current context; restore on bar activation and explicit
  focus. A bar's state glyph is IMP-118's.
- Publish a window's minimise and restore on the event stream (SL-033's feed:
  the snapshot difference in `src/model/events.lisp`, `state-snapshot` /
  `publish-state`). User note 2026-12-16; see also IMP-159.

## Non-Goals

- Bar contents, counts and buttons (IMP-118); the title-bar mechanism from
  SL-024 / SL-026 is reused.
- Detach / reattach semantics change; a picker for restoring or attaching (a
  config prototype like the others).
- A noctalia panel surface: complementary at most, never the handle (a session
  with no plugin would leave a window invisible). A follow-up.
- Persistence changes beyond the one mark riding the existing tree snapshot.

## Design Questions

- **Vertical bar primitive.** Rotated text step versus an orientation on the
  bar; label direction; how `bar-tab-steps` and `bar-press-regions` generalise
  along the long axis; whether a minimised container's own bar rotates too.
- **Detach all minimised.** Which cells does "the current context" cover (the
  presented cell, or every cell of the current context)? Detach only, or also
  moving elsewhere?
- **Container minimise** where the rule already folds all non-active children
  (accordion): what the mark does there.
- **Client `minimize_requested` arriving before manage:** the adoption outcome.
- **An axis-less user rule:** the folded-strip fallback's geometry.

## Affected Surface

- `src/model/tree.lisp` (marks), `src/model/plan.lisp` (placement/plan
  currency), `src/model/chrome.lisp` (bar handle, hidden client, vertical bar
  steps and regions), and the rule renderings in `src/model/builtin-rules.lisp`
  (accordion, share-h, share-v, run-h, master-stack, show-floating).
- `src/wm/paint.lisp` and the chrome applier (rotated text).
- `src/river/river.lisp` (capabilities, hide/show, minimise event) and
  `src/wm/wm.lisp` (adoption, command effects).
- `src/model/restart-state.lisp` (the mark in the tree snapshot).
- `src/model/events.lisp` and the publish-point snapshot
  (`src/wm/restore.lisp`, `state-snapshot` / `publish-state`) for the
  minimise and restore events.
- `src/commands/commands.lisp` (toggle command, detach-minimised command,
  binding).

## Verification

Toggle minimise on a float, a `share-v` tile, a `share-h` tile and a `run-h`
column, and restore each by its bar and by focus; assert the client is hidden,
the placement stays in the tree and comes back to its slot and order, the
vertical bar draws rotated in the right slot and takes presses, focus never
lands on a hidden client, cycling skips it. Minimise a container and a
`tabbed` child. `detach all minimised` empties the current context's shelf to
orphans and leaves other occurrences alone. Detach a minimised window and
reattach: lands visible. Restart with a minimised window: returns minimised and
adopts hidden. A client `minimize_requested` is honoured and the capability is
advertised. Run the gate, headless integration and default perturbation.

## Summary

## Follow-Ups

- Glossary entries in PRD-002 (shade, fold, shelve, and the minimised mark) at
  reconcile.
- IMP-118: the minimised state glyph and bar button.
- IMP-166: restoring movement mode (prototype-driven).
- A picker mode for restoring minimised windows (config prototype).
- noctalia surface: expose the mark and a restore command, prototype a plugin
  entry.
