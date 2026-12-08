# Clip each window to its placement, so a client that outgrows its tile is trimmed

## Path

Informal, as part of the IDE-021 prototype exercise: an abbreviated design
(`design.md`) and plan (`plan.md`), no design run, no phase sheets, no criteria
ids. Status moves design → plan → started → audit by hand. Working notes and the
harvest are in `notes.md`.

## Context

IMP-115, from IDE-021's first eyes-on pass. A placement is advisory to the
pixels: orrery says where a window goes and what size to propose, and nothing
trims the window when it does not comply.

- River draws a window at the size its **client** committed — `renderFinish`
  sets the scene node from `rendering_sent.width/height`
  (`river/Window.zig:974`); `rendering_requested` carries x, y, hidden, border
  and the two clips, no size.
- A resize is only a proposal (`propose_dimensions`, a manage sequence, 100 ms).
  A terminal that snaps to character cells, or any client with a minimum size,
  stays bigger than its tile.
- With no clip, the surface paints at its own size from the tile's origin
  (`applySurfaceClip`, `river/Window.zig:1108`: both boxes empty ⇒ no
  clipping), over its neighbours; `raise-operations` puts the focused tile on
  top, so the seam follows focus. That is the "z-order wrong for a sibling" a
  folded accordion showed.
- The asymmetry is already recorded in orrery: `window-drawn-rect`
  (`src/model/plan.lisp:711`) exists because of it, and `mem.river.clip-boxes`
  names the two clip requests as the only mask river offers.

The two clip requests are already generated and callable in the loaded protocol
system (`river-window-v1-set-clip-box`, `-set-content-clip-box`); orrery sends
neither. Both are **rendering** state, so they belong in the render path beside
`:position`, not in the manage path beside `:propose`.

## Scope & Objectives

1. **Send a clip box per visible window, computed from its placement.** In
   `window-render-operations` the tile is already rounded and the aligned
   window origin already computed, so the box is the tile expressed relative to
   that origin — `(rect − window origin)`, window-local, negative x/y allowed.
   Sent with `:show`/`:position` on every render, so no staleness bookkeeping
   is needed: the state is recomputed from the plan each time, and a clip
   derived from the same values cannot go stale.
2. **`set_content_clip_box`, not `set_clip_box`.** River trims a window's
   decoration surfaces by its window clip box, and the rings and shadows drawn
   round a placement are decorations, so a window clip cuts away the chrome (the
   first cut did exactly that: no focus rings anywhere). Only the client's
   content is trimmed. Orrery draws no compositor borders, so the border clause
   of the content clip never applies.
3. **Reconcile chrome with the clip.** Rings, shadows and the selection outline
   currently read `window-drawn-rect` and grow past the tile when a client
   reports a larger size. With a clip, the painted extent is the placement, so
   chrome reads the placement and the size query drops out of those paths. The
   symptom `mem.fact.river.client-outgrows-placement` records — a ring cutting
   through the window it frames — becomes impossible.
4. **Leave hit-testing on the drawn rect, and say why.** River hit-tests
   through the scene (`river/Cursor.zig:417`), and whether wlroots honours a
   surface-tree clip in the hit test is unverified. `hit-rect` keeps reading
   `window-drawn-rect` with a comment naming the clip, so the known limitation
   is stated rather than silently assumed away. *Superseded:* the probe
   (item 5) showed the clip trims input, so `hit-tile` now reads the
   placement (design §4).
5. **Probe the input question once, in a session, and record the answer** on
   IMP-115 and as a memory: clip a window small, click the clipped-away area,
   and see who receives the press. The accordion's strip model turns on it — a
   clipped folded window that still takes input cannot be a strip.

## Non-Goals

- **No new state.** No "clip sent" tracking, no per-window clip slot on the
  plan. The clip is a pure function of the placement and the client's reported
  size, recomputed per render.
- **No mask beyond the tile.** IMP-052's on-screen/clipped classification and
  IMP-102's cross-output bleed are the same request aimed at other rects; this
  slice clips to the placement only. Both are linked, neither is solved here.
- **No animation.** IMP-103's wipes and reveals move the box; nothing here
  moves.
- **No input masking.** Out of reach until the probe says otherwise, and a
  river-side concern then.

## Affected surface

- `src/model/plan.lisp` — `window-render-operations` (the `:clip` op),
  `window-drawn-rect` (removed; the hit test reads the placement),
  `render-operations` docstring.
- `src/model/drag.lisp`, `src/wm/drag.lisp` — `drag-target` and `hit-tile`'s
  callers no longer pass a client size.
- `src/model/chrome.lisp` — rings, shadows, selection outline read the
  placement.
- `src/wm/wm.lisp` — `send-operation` gains the `:clip` case.
- `t/` — render-operation and chrome behaviour tests; the recording fixture.

## Risks

- **A trimmed window that still takes input over its neighbour.** Real until
  the probe answers; the mitigation is that today it takes the same input
  *and* paints there, so this is not a regression.
- **A float clipped to a box it was deliberately given as "at least".** The
  drag floor is `+float-min-side+` (IMP-091 owns the real one); a float smaller
  than its client's minimum would now be trimmed rather than bleeding. Judged
  correct, but visible.
- **Chrome geometry shifting on a client that outgrows its tile**: rings move
  from the client's extent to the tile. That is the intended fix and the one
  visible change to today's screen.

## Open questions

1. Does a clip box trim input? (Probe; `mem.river.clip-boxes` says it does not,
   but that entry is unverified.) **Answered (QUE-011):** yes, the content clip
   trims input.
2. Are popups worth clipping? They escape the window's clip by construction
   (`popup_tree` is a sibling); a popup from a trimmed window will paint past
   it. Out of scope, worth a line in the design.

## Verification intent

- **By test:** a plan with a client reporting a size larger than its placement
  yields a clip box equal to the tile, relative to the window origin; a client
  that fits yields the same box (a no-op clip, by construction); a hidden
  placement yields `:hide` and no clip. Chrome for a client that outgrows its
  tile hugs the tile.
- **By agent:** the request log of a headless render shows one `set_content_clip_box`
  per visible window.
- **By human:** with the accordion prototype loaded, a terminal in a folded
  strip stays inside its strip; the open child is no longer covered.
