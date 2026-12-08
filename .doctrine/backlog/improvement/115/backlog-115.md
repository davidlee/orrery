# IMP-115: Render: trim each window to its placement with a clip box

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

**A placement is advisory to the pixels.** Orrery says where a window goes and
what size to propose; nothing trims the window when it does not comply. The
missing request is `river_window_v1.set_clip_box` (since 2) or
`set_content_clip_box` (since 3), both of which orrery never sends — they appear
nowhere in `src/`.

## Why nothing else trims it

- **River draws a window at the size its client committed, not at its tile.**
  `renderFinish` sets the scene node from the *client*: `window.box.width =
  window.rendering_sent.width` (`river/Window.zig:974`), and
  `rendering_requested` carries x, y, hidden, border and the two clips — no
  size. Position comes from `set_position`; size comes from the client.
- **A resize is a proposal.** `propose_dimensions` is window-management state
  and `manage_finish` waits on the client (100 ms). A client with a minimum
  size, or one that snaps to character cells, simply stays bigger than the
  tile it was given.
- **So the excess paints over the neighbours.** With no clip, the surface is
  drawn at its own size from the tile's origin (`applySurfaceClip`,
  `river/Window.zig:1108`: both boxes empty ⇒ no clip), and z-order decides
  who wins the overlap. `raise-operations` (`src/model/chrome.lisp:609`) puts
  the focused tile on top, so the seam moves with focus — which reads as
  "z-order is wrong for a sibling" when it is really an untrimmed window.

## Why it is worth doing on its own

Three items want the same request and none can have it:

- **IDE-021 (accordion).** A folded child is a strip of a window; until the
  strip trims the window, a terminal covers the open child. The prototype's
  own exit criterion — "does the concertina read?" — cannot be answered
  without this.
- **IMP-101 (scrolling).** Its card already says river "has no clip request"
  in orrery and shapes the design around the output edge. With a clip, a cell
  camera can show part of a window rather than teleporting whole ones.
- **IMP-052 (plan: on-screen, clipped, off-screen).** Records *which*
  placements are clipped; this is the request that *acts* on it. IMP-052's
  third state is inert until a clip can be sent.
- **IMP-103 (motion).** Its table lists the two clip boxes as the machinery
  for wipes and reveal masks.

## Shape

A clip box is **rendering state** (river refuses it outside a render sequence:
`ensureRendering`, `river/Window.zig:751`), which puts it with `:position` in
`render-operations` rather than with `propose_dimensions`. It is also
**sticky**: river resets it only when the window is destroyed
(`river/Window.zig:606`), so a clip outlives the frame that set it and a stale
one survives a layout change — the plan should carry the clip it wants and the
render step send it when it differs from what was last sent, the way zoom
changes are tracked.

For a tile it is cheap: the box is window-local, so a window placed at the
tile's origin clips to `(0, 0, tile width, tile height)`. Showing a *slice* of
a window rather than its top edge (scrolling, a folded child peeking from the
bottom) translates the box by the window origin less the wanted origin — the
same one-line translation IMP-103's table records.

Open questions:

1. **Does a clip trim input?** River hit-tests through `scene.at`
   (`river/Cursor.zig:417`) into wlroots' `interactive_tree`, so whether a
   clipped-away area still swallows clicks depends on wlroots honouring the
   clip in the hit test — unverified here, no wlroots source in the jail. It
   decides whether a strip may be *clipped client content* or must be *our own
   chrome surface*. Measure before designing around it.
2. **Every tile, or only the ones that do not fit?** A clip equal to the
   client's size is harmless but is a request per window per change; sending
   only when the tile is smaller than the window's reported size keeps the
   common case silent, at the cost of a comparison against the size river
   reports.
3. **Popups and decoration surfaces.** `set_clip_box` clips both;
   `set_content_clip_box` clips only content. Which one a tile wants depends on
   where orrery's rings and tab bars live (chrome surfaces, so outside the
   window's own node).

## Picked up

Scoped as **SL-022** (2026-12-09). The design question it turns on is not the
request — both clip requests are generated and callable, and a clip is rendering
state, so it belongs beside `:position` in `render-operations` — but the two
asymmetries it touches: chrome reads `window-drawn-rect` and grows past the tile
today, and orrery's own hit test (`hit-tile`) reads the drawn rect. After the
clip the painted extent is the placement; the hit rect stays on the drawn size
until a probe says whether wlroots honours a clip in the hit test.

## Prototype result (2026-12-09)

Built in **SL-022**, informally, as part of the IDE-021 prototype exercise.
Commits `c55c724b..4ac3f341` on the current branch, gate green (`just gate`,
`just perturb` 19/19). Not yet reviewed; the keep-or-re-slice decision is the
user's and the code is the evidence for it.

What the work answered:

1. **`set_content_clip_box`, and the open question 3 above had its answer wrong.**
   The first cut sent `set_clip_box`, for the border reason; it erased every
   ring and shadow on screen, because a decoration surface is clipped by the
   *window* clip box (`Window.renderFinish` → `Decoration.renderFinish`), and
   orrery's rings and shadows are decorations. `set_content_clip_box` is the
   request whose own words are "excluding borders and decoration surfaces". DEC-226.
2. **Every visible placement, not only the ones that do not fit.** The box is a
   pure function of the placement and the reported size, so it is recomputed
   each render; nothing is tracked and nothing can go stale, which costs less
   than the comparison and the reset path the alternative needs.
3. **Chrome reads the placement** — rings, shadows and the swap outline — since
   the painted extent is the placement. `window-drawn-rect` became
   `window-client-rect` with one caller left, `hit-tile`.
4. **Open question 1 is still open**: no wlroots source here, and it needs eyes.
   Recorded as QUE-011 with the probe written down.

Visible on screen: a client bigger than its tile is trimmed, and its ring hugs
the tile. Functionally a success on the accordion — strips hold their band, the
seam no longer follows focus. What a folded strip still lacks is a bar, which is
IDE-021's per-child chrome problem and not this item's.

## Resolved (2026-12-09)

Kept and patched in place after review (RV-096: 12 findings, no blocker or
major). Commits:

- `00d366f1`: version gate, tidy-ups, and a property test that the clip is in
  the window's own frame
- `8d844296`: the hit test reads the placement

The user's probe answered QUE-011: river's hit test follows the content clip.
DEC-226 is revised to match. IDE-021 is unblocked.
