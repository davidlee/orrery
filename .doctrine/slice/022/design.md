# Design — clip each window to its placement

**Abbreviated, informal.** Part of the IDE-021 prototype exercise: this records
the decisions and the mechanism, not a managed design run — no gate, no review
round. Revise it in place as the work teaches; the scope it serves is
`slice-022.md`.

## 1. The mechanism

`river_window_v1` offers exactly one mask, two rects, both **rendering** state:
`set_clip_box(x y w h)` clips content, borders and decoration surfaces;
`set_content_clip_box` clips content only and re-places the border edges around
the intersection. Coordinates are window-local, `x`/`y` may be negative, `w`/`h`
must be ≥ 0, a zero `w` or `h` disables the box, and both are ignored while the
window is fullscreen (river substitutes the output's box).

Use **`set_content_clip_box`**, and leave the window clip empty.

The first cut sent `set_clip_box`, for the border reason above. It cut away the
chrome. River hands a window's clip box to every one of its **decoration
surfaces** (`Window.renderFinish`, `decoration.renderFinish(&clip)`;
`Decoration.renderFinish` translates that box by the decoration's own offset and
clips its surface tree to it). Orrery's rings and shadows *are* decorations —
`get_decoration_above` / `get_decoration_below`, `src/wm/chrome.lisp` — so the
window clip trimmed away every ring and shadow lying outside the placement,
which is all of them. The user's first look: "not seeing focus rects anymore".

The content box clips the client's surface tree and nothing else, which is what
a placement wants: the content is trimmed, the chrome that goes round it is not.
The protocol's other clause for it — compositor borders re-placed around the
intersection of content and box — is a no-op here, since orrery never calls
`set_borders`. `set_content_clip_box` is `since="3"` (`set_clip_box` is 2); the
manager global is bound at the version river offers, and river makes each
window at its manager's version. Below version 3, render skips the clip, and
the client draws unclipped as it did before (`content-clip-supported-p`).
Otherwise the generated bindings would refuse the request.

Not a mask: `river_shell_surface_v1` has none, so orrery's chrome cannot be
clipped — it is clipped by drawing less of it. Popups escape too (`popup_tree`
is a sibling of the clipped subsurface tree). And a clip is render-time only, so
input is expected to ignore it — § 4.

## 2. Where it is computed

`window-render-operations` (`src/model/plan.lisp:825`) is the one site that
holds all three inputs: the rounded tile (`sendable-rect`), the size the client
reports (`size-of`), and the origin the window is placed at (`align`). Add one
operation after `:position`:

```lisp
(:clip window (- (rect-x rect) x) (- (rect-y rect) y) (rect-width rect) (rect-height rect))
```

that is, the tile expressed relative to the window's own origin — the only
frame the protocol accepts. `x`/`y` go negative when the client is *smaller*
and the tile starts above-left of it (harmless: the box is then larger than the
content, a no-op clip). An outgrown axis gives 0: `align` centres only a client
that fits, and places a larger one at the tile's origin.

`send-operation` (`src/wm/wm.lisp:581`) gains its case beside `:position`:
`(:clip (apply #'river-window-v1-set-content-clip-box (window-proxy window) arguments))`.

**Always emitted, never tracked.** `:show`/`:position`/`:clip` for a visible
placement, `:hide` alone for a hidden one. The clip is a pure function of the
placement and the reported size, so recomputing it per render cannot go stale:
no per-window clip slot, no "what did I last send", no reset path. River applies
`rendering_requested` at `render_finish`, and orrery only renders when dirty, so
this costs one request per window per change — no extra frame.

A window hidden after being clipped keeps a stale clip while hidden; it is
resumed with a fresh one because it is sent with every `:show`.

## 3. Chrome moves to the placement

Rings, shadows and the swap outline read `window-drawn-rect`, which returns
`max(tile, reported size)` — so a client that outgrows its tile drags its ring
out with it, and (in the other direction, when the ring was computed from the
placement) the ring cuts through the window it frames. With a clip, the painted
extent *is* the placement.

Each of the three sites already holds the placement as `rect`:

- `window-ring-strips` (`chrome.lisp:270`) — replace `(window-drawn-rect window rect size-of)`
  with `rect`.
- `window-shadow-strips` (`chrome.lisp:330`) — same.
- `swap-tile-outline` (`chrome.lisp:541`) — same, over `(placement-rect placed)`.

`size-of` stays: `client-origin` still needs it, because chrome items are
window-relative (`(- x ax) (- y ay)`) and the origin is where the client sits.
Only the growth goes.

## 4. Hit-testing reads the placement

River's hit test follows the content clip: a press on a pixel the clip removed
does not reach the window. QUE-011 asked this. The user answered it by probing
the accordion prototype on 2026-12-09, against `mem.river.clip-boxes`' earlier
expectation. So orrery's `hit-tile` reads the same rect that paint and chrome
read: the placement, grown by the rings drawn around it.

`window-drawn-rect` is removed, not renamed. The client's reported size is no
longer passed to `hit-tile`, `drag-target` or `swap-outlines` (`8d844296`).
Paint, input and chrome now read one rect.

The first version of this section kept the hit test on the client's committed
extent, on the opposite assumption. DEC-226 records the revision.

## 5. Tests

Behaviour, through the public entry points (`render-operations`, the chrome
builders), with the existing fixtures (`t/fixtures/`: `plan-from-literal`,
`sizes-of`, `reported-sizes`).

1. A client reporting larger than its tile yields the tile as its clip box, in
   window-local coordinates, negative offsets included.
2. A client that fits yields the same box (bigger than the client — a no-op
   clip by construction, and the reason no clamp is needed).
3. A hidden placement yields `:hide` and no `:clip`.
4. A ring round a client that outgrows its tile hugs the tile, not the client.
5. `send-operation` sends `set_content_clip_box` for `:clip` (the request layer, if the
   fixture can record it without a connection; otherwise the op list is the
   contract and this is a `VA` check).

What the tests cannot state: that the compositor actually trims. That is the
`VH` probe — clip a window small, look, and click the clipped-away part.

## 6. Deferred, and why

- **Clip to other rects.** IMP-052's on-screen/clipped classification and
  IMP-102's cross-output bleed want the same box aimed at a different rect. The
  mechanism built here is per-window with a caller-chosen rect, so both are a
  later decision about *which* rect, not a second mechanism.
- **Popups.** Escaping by construction; a popup from a trimmed window paints
  past it.
- **Input masking.** Not deferred, and not a separate mechanism: the content
  clip masks input as well as paint (§4).
