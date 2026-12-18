# IMP-185: Pointer drag feel: hint appearance, band width, thresholds, cursor shapes, plain-bar drags

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

The feel half of RFC-007, split from SL-040 when the user made SL-040 a designed
slice for the core (2026-12-18: "1. with the follow up maybe a prototype"). Likely
a prototype run (`PROTOTYPE.md`) or tuning in the user's config, once SL-040 has
landed the drop model with its tunables exposed.

- The hint's appearance per operation, and its colours as style keys (RFC-007 Q9a,
  Q9b).
- Container band width and climbing at nested shared edges (Q3); the tab-slot rule
  and a drop on the dragged window's own bar (Q3b).
- The start threshold for bar drags, and accidental drags (Q8; sway#3328 in
  `rfc-007-prior-art.md`).
- Cursor shapes: `grabbing`, resize arrows, `no-drop` (Q9b). Binding
  `wp_cursor_shape` is `IMP-066`; check whether orrery's protocol bindings cover it.
- Plain drags on every title, tab and folded strip (Q8), if SL-040 leaves them.

Trigger: SL-040 done.
