# IMP-050: REQ-023 focus-move timing: measure with SL-010's headless timing harness (pressed event to render_finish sent), with its negative control

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Scope (widened 2026-12-05 by DEC-107)

REQ-023 bounds context switch and focus move at 50 ms p95 from the key press
to the visible result, against headless river. SL-010 measures only orrery's
share of the context switch: the pressed event received to `render_finish`
sent, for the render that shows the incoming context, with two negative
controls (a 60 ms sleep; a no-op switch). That is a lower bound.

This item owns the rest:

1. Focus-move timing with SL-010's harness and its controls.
2. The end-to-end key-to-visible measurement for both commands: a key-press
   timestamp taken inside the injector, and a headless river signal that a
   frame was presented (none is known yet: research first).

REQ-023 is fully verified only when this item lands.
