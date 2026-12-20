- `run-h` column rects (`run-columns`) and container entry rects have fractional
  edges. Only leaf placements are rounded (`round-rect`).
- The camera must be a whole number of pixels (DEC-218). A fractional camera
  moves every tile off whole pixels, `sendable-rect` refuses them, and each
  manage sequence is skipped, so nothing draws.
- `camera-following` keeps a fractional result for a fractional rect, so
  round a rect before following it (as `strip-camera`'s `followed` does).
- The test fixture `*strip*` hides this: its columns are 1/3 of 960, all whole.
  In a camera test, also use a fractional `:width`, e.g.
  `'(run-h (:width 2/7 :margin 16) a b c (share-v () d e) f g)`, and assert
  `(integerp (camera-slide camera))`.
- Found when IMP-175 broke the live session on promotion (x -4148/5).
