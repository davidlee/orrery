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

## Note 2026-12-24 (SL-051 audit, RV-298 F-8): accepted residual

A second double fault in a report's path, accepted by the user on
2026-12-24 and recorded here at their direction. A runaway custom `:report`
(or PRINT-OBJECT) rendered during a step's own stack-exhaustion unwind, while
the guard page is still down, kills SBCL. DEC-444 as amended trusts custom
reports and renders them in the sink. No type-only rendering mechanism: it
needs two coinciding bugs, and SBCL 2.6.9 does not expose the guard page's
state. The test `the-cleanup-survives-a-deep-report` keeps the deep-list case
under the default sink; the runaway case runs under the recording sink as a
named residual.

The chrome destroy part of this risk changes at SL-051's reconcile (DEC-448:
destroys retain on failure); the create and draw cleanup stays open.

## Note 2026-12-24 (SL-051 reconcile, REV-056): destroys retain on failure

SL-051 delivered DEC-448: a chrome surface that fails to destroy keeps what
it has not released and stays listed, and each surface and each raise is its
own containment point. The risk stays open for create and draw cleanup.
