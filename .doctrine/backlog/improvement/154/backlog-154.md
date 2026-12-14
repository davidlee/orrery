# IMP-154: Single-pixel buffers for all one-fill chrome (rings, frames, outlines)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Context

SL-030 adds a single-pixel buffer (`wp_single_pixel_buffer_manager_v1`), scaled
by a `wp_viewport`, for the pad dim only (DEC-288), chosen by the dim's key. The
user limited it to the dim for that slice (RV-156 F-1, 2026-12-14).

Rings, frames and selection/swap outlines are also one uniform fill
(`rect-outline`, `src/model/chrome.lisp`), so they could take the same path and
skip a `wl_shm` buffer and its upload per strip.

## What the general path needs

- Choose by picture (one fill covering the item), not by key.
- A viewport decided per draw: `draw-chrome` reuses a surface across picture
  changes, so a key whose picture moves between one fill and more (a bar with
  and without its label) must gain or drop its viewport when the buffer kind
  changes. SL-030 makes the viewport once, at `give-chrome-role`, which is only
  safe because the dim's key is always one fill.
- A test of a reused key flipping between the two buffer kinds.
- Live check that river scales every such surface correctly.
