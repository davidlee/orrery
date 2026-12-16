# Minimise: shade, fold and shelve a window without detaching it

## User Impact

A window can be parked out of the layout while staying attached to its context.
The client is hidden; its bar is the handle where the rule provides one.
Activating the bar or explicitly focusing the window restores its occurrence.
Ordinary navigation leaves minimised occurrences alone.

One state, three renderings:

- **shade** — a floating window: only its bar is left, where its title was (a
  float's title lies above its box), or at the box's top when titles are off;
- **fold** — a child of a vertically stacked parent: a horizontal bar in its
  slot, bar height tall, siblings take the height;
- **shelve** — a child of a horizontally arranged parent: a vertical bar in its
  slot (rotated −90°), bar thickness wide, siblings take the width.

Rules own collapse geometry through a shared fixed-extent split (DEC-316).
A container collapses as one child of its parent. `tabbed` keeps a minimised
child as a differentiated tab; `overlay` hides it without a handle, so explicit
focus restores it. A rule that does not own collapse gets a horizontal folded
strip over its slot. Vertical strips rotate the whole bar picture −90°,
bottom-to-top; thickness is the rule's `:bar-height` override or style bar height
(DEC-324). A minimised master in `master-stack` joins the stack rows, with the
first non-minimised child becoming master. A side column with no open window
gives up its width, and one full-width column takes over when neither side has
one (DEC-343). Minimised bars and tabs have their own style colours (DEC-346).

Clients that ask to be minimised are honoured (`capabilities.minimize`). A
command detaches every minimised occurrence of the current context at once.

## Context

IMP-117 (minimise to its bar) and IMP-151 (shade a float in place) were discussed
as one UX model on 2026-12-15. This slice is the whole of both items' agreed
model.

The out-of-the-way verbs are distinct: a rule-derived fold (tabs, accordion),
minimise, detach (loses the occurrence and its slot), close. Detach is a
structural verb; minimise is a display verb. A detached window becomes an
orphan only when no attachments remain.

Agreed bones (2026-12-15):

- **State** — `:minimised :on/:off` on window or container occurrences;
  absence means not minimised. Minimise is not a third zoom. Persist through
  the existing marks field and bump the restart format from the landing
  baseline; preserve the live arrangement with a one-off conversion before
  upgrading (DEC-325).
- **Scope is the occurrence** — minimised in the context where parked, visible
  where attached; detach drops the mark with the occurrence; reattach and
  `move-window` land visible; minimising an orphan is impossible by construction.
- **Focus** — suppression means the occurrence or an ancestor is minimised,
  not merely hidden by its rule. MRU, layer-order, sibling and directional
  focus skip suppressed occurrences; stored history retains them. Low-level
  focus refuses rather than restoring implicitly. Explicit focus restores the
  target and its ancestor path in that occurrence only, preserving sibling
  marks and existing ownership/context restrictions (DEC-328).
- **Container activation** — restore the container, then focus its most recent
  eligible descendant. If all descendants are individually minimised, show
  their rule-provided handles but focus none; their marks survive. The caption
  falls back to remembered recency/tree order without requiring active content
  (DEC-331).
- **Parked groups stay parked** — a tree edit inside a minimised container keeps
  its mark, and when the container collapses into its last child, that child is
  minimised. Today's tree edits drop the marks of containers.
- **Arrivals are visible** — a new, attached or moved window is placed by the
  most recent tile that is not suppressed, never inside a minimised container.
- **Hidden layers** — restoring an occurrence does not itself show a hidden
  layer; `focus-window` shows it first, except a pad's, which stays refused
  (DEC-322). A refused focus clears no mark.
- **Zoom and proposals** — minimisation suppresses active content, zoom and
  size proposals, including descendant clients of a minimised container.
  Preserve zoom intent and child marks. Restoring and focusing applies the
  then-current zoom state. Ordinary hidden tabs still receive their full-size
  proposals under DEC-034. A window never sent a size, minimised or in a hidden
  pad or layer (ISS-048), is sent 0 × 0 once, so that
  river starts it (DEC-326).
- **Client request** — mark only the currently presented owning occurrence,
  including a pin or shown pad when it owns the window; ignore an attached
  window's request when no occurrence is presented. Before adoption, consume
  a one-shot pending request on the destination chosen by normal placement or
  a claim, before rendering or taking focus. It is not a client-wide preference
  and does not spread to later attachments. Context switching presents each
  occurrence's stored state without changing the other. Advertise
  `capabilities.minimize` once honoured (DEC-336; DEC-156 amendment).
- **Float gestures** — click focuses an open float or restores a shaded one
  on release without a drag. Double-click toggles the state at the first press,
  so a second click cannot re-minimise a just-restored window. Crossing a small
  movement threshold commits to drag and cancels click recognition; a shaded
  drag stays shaded and leaves keyboard focus alone. Cancellation never
  restores; the full-size window returns at the moved bar position (DEC-333).
- **Tile gestures** — double-click minimises any window by its own title bar; one
  click restores. Bar presses within the double-click interval after a restore
  are ignored. Tabs and container bars do not take double-click (DEC-344).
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
- Reuse river's existing `hide` / `show` operations, advertise
  `capabilities.minimize`, and handle `minimize_requested` before adoption and
  on an attached window's presented owning occurrence.
- Publish minimisation suppression distinctly from ordinary rule hiding;
  render shade for floats, horizontal fold and vertical shelve under the
  rule-specific contracts in DEC-316. Carry bar orientation through the
  picture/painter and hit regions without adding a text primitive (DEC-324).
- Commands: `minimise` on the selection (container, run or focused window; the
  root is refused) and `restore-last`, the most recently used minimised window of
  the current context (DEC-345); restore on bar activation and explicit focus.
  Add double-click on window title bars (DEC-333, DEC-344) and click/drag
  discrimination on floats (DEC-333). A bar's state glyph is IMP-118's.
- The `:bar-minimised` style colours for minimised bars and tabs (DEC-346).
- Detach every minimisation-suppressed occurrence of the current context,
  including floats and all descendants of a minimised container, ignoring
  selection. Do not target a pin/pad merely because it holds keyboard focus.
  Reuse batch detach and its history cleanup; preserve attachments elsewhere,
  close no client, and fall back in focus without restoring anything (DEC-335).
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
- Persistence changes beyond the mark, its validation and format bump; no
  general migration framework.
- Float title defaults or missing initial title rendering (IMP-171); ordinary
  float titles already exist (IMP-158). This slice adds shade and its gestures.
- Multi-output support; the current implementation has one cell per context.

## Settled Inquiry

All thirteen inquiry nodes are resolved: DEC-316 (rule geometry), DEC-324 (bar
orientation), DEC-325 (marks and restart format), DEC-326 (zoom/proposals),
DEC-328 (focus), DEC-331 (container activation), DEC-333 (float gestures),
DEC-335 (bulk detach), DEC-336 (client request timing and occurrence scope),
DEC-343 (master-stack columns), DEC-344 (double-click on tiles), DEC-345
(commands), and DEC-346 (colours and the directional skip).
The managed design run holds the map; these decisions shape the authored design.
The restoring movement experiment remains IMP-166; picker and panel work remain
config-first follow-ups, and IMP-171 is separate.

## Affected Surface

- `src/model/tree.lisp` (marks), `src/model/plan.lisp` (placement/plan
  currency), `src/model/chrome.lisp` (bar handle, hidden client, vertical bar
  steps and regions), and the rule renderings in `src/model/builtin-rules.lisp`
  (accordion, share-h, share-v, run-h, master-stack, show-floating).
- `src/wm/paint.lisp` and the chrome applier (whole-picture bar rotation).
- `src/wm/seat.lisp`, `src/wm/drag.lisp` and the model's focus/gesture helpers
  (restore paths, suppression filtering, bar activation and click/drag state).
- `src/river/river.lisp` (capabilities, hide/show, minimise event) and
  `src/wm/wm.lisp` (adoption, command effects).
- `src/model/restart-state.lisp` (the mark in the tree snapshot).
- `src/model/events.lisp` and the publish-point snapshot
  (`src/wm/restore.lisp`, `state-snapshot` / `publish-state`) for the
  minimise and restore events.
- `src/commands/commands.lisp` (`focus-window` and navigation) and a new
  `src/commands/minimise.lisp` (`minimise`, `restore-last`, `detach-minimised`).

## Verification

Minimise a float, a `share-v` tile, a `share-h` tile and a `run-h`
column, and restore each by its bar and by focus; assert the client is hidden,
the placement stays in the tree and comes back to its slot and order, the
vertical bar draws rotated in the right slot and takes presses, focus never
lands on a hidden client, cycling skips it. Minimise a container and a
`tabbed` child. `detach all minimised` empties the current context's shelf to
orphans and leaves other occurrences alone. Detach a minimised window and
reattach: lands visible. Restart with a minimised window: returns minimised and
adopts hidden. A client `minimize_requested` is honoured and the capability is
advertised. Exercise early requests with ordinary placement and claims; verify
that hidden tabs still receive proposals but minimised clients do not. Switch
between minimised and unminimised occurrences without changing their marks.
Check nested restore paths, all-minimised containers, preserved zoom intent,
default navigation skips, and ownership by a higher displayed tier. Double-click
an open and a shaded float; single-click restore must not wait for the double-click
interval or re-minimise on the second click. Drag past the threshold and back;
it remains a shaded drag. Cancellation does not restore. Run the gate, headless
integration and default perturbation.

## Summary

Inquiry complete and accepted as sufficient; the design is drafted and in review (RV-214).

## Follow-Ups

- Glossary entries in PRD-002 (shade, fold, shelve, and the minimised mark) at
  reconcile.
- IMP-118: the minimised state glyph and bar button.
- IMP-166: restoring movement mode (prototype-driven).
- IMP-171: default float title visibility and the missing initial display.
- A picker mode for restoring minimised windows (config prototype).
- noctalia surface: expose the mark and a restore command, prototype a plugin
  entry.
