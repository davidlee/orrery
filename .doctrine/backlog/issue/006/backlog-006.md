# ISS-006: Tab bar overlaps an item whose top lies inside its outer band (1-px tile under a reserve)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found in SL-005 PHASE-06 (charter C1, 2026-12-04).

Design § Desired chrome → Tab bars: a bar reaches `seam + O` (seam = reserve
bottom + before; O = the outer band), and only a descendant whose top lies
*exactly* on the seam gives way. A descendant whose top lies strictly between
seam and seam + O neither gives way nor is clear of the bar, so its outer-ring
run (or a nested bar's top) overlaps the bar's lower band.

Evidence (Opus green worker's probe, test style gap 10, rings 1 and 2, bar 20,
area 1000×600):

- `(tabbed () (share-v () (a 1) (b 999)))`: a's tile rounds to 1 px; b's
  border top is 26 (seam 25). Overlap `((:ring b :top) (5 26 990 2) (:bar 0)
  (5 7 2 20))`.
- `(tabbed () (share-v () (a 1) ((tabbed () b c) 999)))`: the inner bar starts
  at 26, does not drop, overlaps the outer bar.

The property `chrome-fills-do-not-overlap` (design C-211) practically never
draws such a tree (0 defects in 220k trials over two seeds). Resizes keep a
share ≥ 1/20 (`*minimum-share*`), so it needs a tile under O px high: tiny
areas or extreme literal weights.

Options for a design decision: give way when the top lies in [seam, seam + O)
(clip to the bar's lower edge); or stop the bar at the first descendant's top.
Either changes design wording around DEC-040's giving-way rule; needs a user
call. Add a pure test for the chosen behaviour and bias the generator toward
1-px tiles under a reserve.

## User ruling (2026-12-05)

Deferred to SL-005's audit. User: "it sounds a bit like a case of 'let's
not do that then'". The case needs a tile under the outer band's height
(about 2 px) under a reserve, which interactive resizing cannot make
(`*minimum-share*`). So the audit should look for a fix that makes such
tiles impossible or harmless before it changes DEC-040's give-way
wording.
