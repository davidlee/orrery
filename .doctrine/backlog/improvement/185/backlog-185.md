# IMP-185: Pointer drag feel: hint appearance, band width, thresholds, cursor shapes, plain-bar drags

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Landed:** SL-040 done; drop model, hint and thresholds landed: *drop-band-width* (src/model/drop.lisp:27), *drag-threshold* (src/model/gesture.lisp:8), *drop-hint-colours* (src/model/chrome.lisp:1024), *drop-outline-width* [read]; title and folded-strip holds tested (t/drag-session.lisp:1976, :2055) [read]. These are global defparameters, not style keys (no drop/hint keys in src/model/style.lisp) [read]. No wp_cursor_shape binding; IMP-066 open [read].
- **Left:** Style keys for hint appearance, Q3 nested-edge/tab rules, cursor shapes (IMP-066), Q8 tuning; tab drags unverified.
- **Out of date in the text below:** "Trigger: SL-040 done" is now met; otherwise accurate.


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
