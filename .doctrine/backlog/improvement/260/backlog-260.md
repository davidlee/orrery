# IMP-260: New windows with a parent open as floats, centred on the parent

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Split from IMP-091 (user, 2026-12-28): the first of four small items. It covers the
parented half of REQ-016's criterion "Dialogs and windows with a parent float by default".

## Sketch (agreed by the user, 2026-12-28)

- **Record the parent.** River sends a `parent` event, null for none; orrery has no method
  for it (`src/river/river.lisp`). Add a `parent` slot on the window and the method that
  writes it. River sends it in the same batch that announces a window
  (`river/Window.zig:530`), so a parent set by then is known at adoption. Forget it when the parent closes.
- **Decide at adoption, once.** One setting holds a predicate of a new window; its default is
  true for a window with a parent. The user's config replaces it to float more, fewer or none.
  Only ordinary adoption asks it (`place-adopted`, `src/wm/wm.lisp`): a window placed by a claim
  or a restore goes where that says.
- **Place.** The float is centred on the parent when the parent is shown in the current
  context, else on the area, and moved to stay inside the area. Its size is the one it
  remembers, else half the area each way, but not below the client's minimum. IMP-261
  replaces the half. One pure function in `src/model/plan.lisp`, beside `opened-float-box`.

Not included: keeping a child stacked directly above its parent, moving or closing it with its
parent, and a parent set after the window was placed.

## Resolved (2026-12-28)

Done as sketched, in b289c114. The setting is `*new-window-floats-p*`; its default is
`dialog-p`. SPEC-003 (adoption), SPEC-005 (policies) and `docs/layout.md` follow. Gate,
perturb and cold-cache lint are green.

Settled while building:

- A dialog that takes the focus shows the context's floats when they are hidden: an app may
  wait on a dialog the user cannot see.
- A setting that fails is reported, and the window opens as if it were false.
- A window claim that gives no box names only a context, so its window can still open as a
  dialog there. A claim with a box, as a pad's, decides the place itself.
- A pending split is left for the next window.

Not checked: a real client. The tests send the event to orrery's own handlers.

Known gaps:

- A fullscreen parent that takes the focus back covers its dialog, as fullscreen covers
  every float (SPEC-003).
- The title bar is not counted when the dialog is centred, so on a dialog as high as the area
  it is off the screen. IMP-263 may remove the bar.

## Reopened and fixed (2026-12-28)

The user: "a dialog appearing under its parent seems .. not how it should work". The first
version left two ways for that to happen. Both are fixed, in 66746b45:

- **Tier.** A dialog of a window in a pad, or of a pinned one, opened in the current context,
  beneath it. It now opens in the cell that shows its parent, and takes the focus there.
- **Stacking.** Floats stack by focus recency (DEC-182, amended), so focusing a floating
  parent raised it over its dialog. A dialog is now always stacked above its parent's float.
  This takes in what the sketch left out as "keeping a child stacked directly above its
  parent".

The fixture `tiers-wm` (`t/commands.lisp`) registered its windows as one nested list. Fixed.
