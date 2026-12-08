# IMP-112: The pointer's hit area is the drawn rect: a window's own rings are pressable

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Problem

`hit-tile` decided a hit on each window's **placement rect** — the space the
client draws in — while orrery draws the rings *outside* that rect. So a press
on a window's own border was a press on nothing: it fell to whatever the plan
had beneath, or to no window at all, and no drag started there. The border is
the most obvious edge to grab for a resize, and for a small float it is most of
what is left.

Surfaced while testing a float's resize floor (IMP-111): the floor guarantees a
10 px window, but at that size the *pressable* area was the 10 px client inside
a 24 px tile, with its 3 px ring dead on each side.

## Sketch

The hit rect is what orrery draws for the window: `hit-rect` — the placement
grown by every ring the style draws, reserved or not (`rings-width`, new), the
placement itself under no style. A reserved ring is inside the border box, an
unreserved one is drawn outside it over the shadow: the window owns both. What
is *not* drawn is not hit:

- the gap between a window and its tile's edge: drawn by nothing, dead as before;
- the shadow: drawn below the window, and outside the border box (§ Shadows);
- what the client draws: unchanged — a client that takes a smaller size than it
  was given leaves its unused space still hittable, and one that overflows its
  placement is not hit on the overflow, since the border box ends where the
  placement does.

One rule for tiles and floats alike, since the rings are drawn the same way for
both. Nothing else changes: the z-order and focus rules of `hit-tile` stand.

## Resolved

Landed with IMP-111's follow-up. `src/model/plan.lisp` gains `hit-rect`, and
`hit-tile` reads it; `src/model/style.lisp` gains `rings-width`, which
`chrome.lisp`'s ring strips also use instead of its own `reduce`. SL-016 § The
pointer now states the drawn rect as the boundary (it previously stated the
placement rect), and § Shadows' cross-reference follows.

Tests: a point on a tile's drawn border hits it and one past the outer ring does
not; an unreserved ring is hit outside the border box; a float's border takes
the press from the tile beneath; the zoom test's "outside the zoom rect"
boundary moves out to the drawn rect, with the ring band asserted to be the
window's.
