# ISS-056: hit-tile may miss a folded container strip outside the tiled path (float or upper tier)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found during SL-040's design review (RV-250 F-17, disposer note, 2026-12-18). Not yet
reproduced: inference from the code.

- `plan-hit-rects` and `hit-tile` (`src/model/plan.lisp:1336`, `:1347`) derive hits
  from window frames (`plan-item-frames`, `src/model/chrome.lisp:570`). A folded
  container's strip is container-owned, so it is not in those frames.
- `hit-tile`'s docstring says "A tile's folded strip has its own activation path", so
  the tiled case is covered. Open: a folded *floating* container's strip, or a strip in
  a tier above, under today's click and focus paths.
- SL-040 adds `layer-shows-p` (hit rects or placed bars) for drop blockers only; it
  does not change `hit-tile`.

Next: reproduce with a folded floating container over a tile; click its strip; check
which window takes focus. Related: ISS-055 (Super+arrow and a press resolve a folded
strip to different windows).

## Reproduced 2026-12-24 (SL-054)

A plain press on the strip is right: it resolves through the chrome surface. A swap
press on it, or on a minimised floating container's bar, grabs the tile beneath.
