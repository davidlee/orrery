# RSK-006: Chrome cleanup that fails part way strands what it had not released (double fault)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by SL-005 PHASE-12's review (F-1). Only on a double fault: an operation
fails, then a request inside its cleanup fails too.

- `create-chrome` before the commit: cleanup is `destroy-chrome-surface` then
  `free-buffer`, sequential. If a destroy request signals, the new buffer
  (wl_buffer, pool, mapping, memfd) and any unreleased surface objects leak;
  the chrome-surface is in neither the live table nor `unmapped`.
- `draw-chrome` before the commit: the new buffer is freed in an
  `unwind-protect` even when the removal's destroy-at-once failed before
  `wl_surface.destroy` went out, so its attach may still be pending (EX-1:
  freed only after the pending attach is gone). Wayland clears pending state
  on a buffer's destroy, so likely harmless.
- `unmap-chrome`: null emit fails, then `destroy-chrome-surface` fails — the
  surface and its buffers are stranded.

Reviewer's suggested shape: on a failed cleanup, put the leftovers on
`unmapped` (a chrome-surface holding the new buffer as retired); `releasing`
makes the next render or teardown finish without releasing anything twice.
Design § Applying operations (failure) is silent past "if that emit fails too,
the surface is destroyed at once".
