# ISS-032: Floating rings are raised as one group beneath every float, so an intersecting float cuts a lower float's ring

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found 2026-12-10 by the RFC-003 review, confirmed by the user: two intersecting
floats lose their focus ring at the intersection.

## What happens

`raise-operations` (`src/model/chrome.lisp:914`) raises chrome in groups:
every floating `:ring` item first, then every float as `:top`. So a float's
ring sits below **every** float, not just its own. Where two floats overlap,
the higher float's client surface cuts the lower float's ring band.

The visible case is the focused float's ring under an intersecting unfocused
float. Focus raises the float's client (DEC-182, by recency), but its ring was
raised in the earlier group; the overlapping float's client — above every ring,
below the focused client — draws over the focused ring at the intersection.
Since DEC-242 the ring is its own surface, so ordering is the only thing that
decides the overlap.

## Where the grouping is right, and where it stops

The grouping is deliberate above the floating layer: unfocused tiled rings
below the bars (a bar owns its seam), the focused tiled ring above them (the
focus ring may cross a neighbouring bar), then floats, then the interaction
outlines. `t/chrome.lisp`'s
`rings-are-raised-after-the-bars-and-before-the-floats` encodes exactly that,
and it is the test the fix changes.

It fails only at the boundary between floating rings and floats. The floating
layer needs per-float order — `(ring, client)` interleaved, bottom to top in
plan order — so a float's ring is above the floats below it and below the
floats above it.

## Scope

- Independent of RFC-003 and IMP-114: this is the layer that exists today.
  IMP-114 generalises the same rule to per-layer, then per-float, once there
  are several floating layers.
- DEC-182's consequence "Rings are decorations attached to their window and
  need no change" is stale since DEC-242; the interleaving is that change.
- QUE-014 (a ring against an adjacent bar) is the neighbouring question and
  may fall out of the same per-surface ordering.

## Verify

Extend the existing raise-order fixture in `t/chrome.lisp` with two floats
that overlap and focus the lower one: the focused float's ring is unbroken
along the intersection, and a lower float's ring still passes under a higher
float's client.

## Repair and verification

916daca8 interleaves the ring strips and client of each visible float in plan
order. The raise-order regression includes overlapping floats, a hidden float,
the focused tile and the selection outline.

In headless River, client A occupied (261, 149, 632, 352) and client B occupied
(514, 290, 632, 352). With B focused on b8069f21, its left ring at (513, 350)
showed A's background. The same ring was visible outside the overlap at
(513, 550). On 916daca8 both sample points match the focused ring's colour.
Focusing A gives the same result on its right edge. The rear ring samples
inside the front client remain occluded in both directions.

In each focus order, all 168 sampled consecutive border pixels inside the
overlap change from the rear client to the same colour as the exposed part
of the focused ring.
