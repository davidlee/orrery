# IMP-260: New windows with a parent open as floats, centred on the parent

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Split from IMP-091 (user, 2026-12-28): the first of four small items. It covers the
parented half of REQ-016's criterion "Dialogs and windows with a parent float by default".

## Sketch (proposed 2026-12-28, not agreed yet)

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
