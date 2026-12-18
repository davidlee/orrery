# REV REV-045 — PRD-001: pointer drags move and insert (RFC-007)

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

RFC-007 settled the pointer-drag model with the user on 2026-12-18 (Q1-Q10, umbriel's
model adapted): a drag moves a window to where it is dropped; swap becomes Alt held at
the drop. PRD-001 still says Super plus left-drag swaps (section 6 "Pointer", REQ-016's
criterion 2 by omission of floating containers). Approved by the user in session,
2026-12-18 ("yes" to the proposed passages).

## Changes

- **PRD-001, new FR-024 "Arrange windows by pointer drag"** (functional, pending),
  added with `spec req add` (a `introduce` row is refused for a PRD owner). Statement:
  "A pointer drag moves a window to where it is dropped, within its cell, and shows
  where it will land before the drop." Eight acceptance criteria, as proposed: nearest
  side and container band; title bar or tab joins as a tab; plain bar drags past a
  threshold; Alt swaps, live; drops cross tiled and floating trees, a lone float groups
  in its box; secondary button toggles tiled/floating; one marker and the cursor;
  other tiers and outputs refused.
- **REQ-016, criterion 2.** Before: "Modifier plus drag moves a floating window;
  modifier plus secondary drag resizes it." After: "Modifier plus drag moves a
  floating window, or a floating container as a whole; modifier plus secondary drag
  resizes it."
- **PRD-001 section 6 "Pointer".** Before: "Super plus left-drag swaps the grabbed
  window with the window it is dropped on; while dragging, outlines mark both. Each
  pointer action has a key: grow and shrink keys resize, and `swap-last` swaps the
  focused window with the previous one." After: "Super plus left-drag moves the grabbed
  window to where it is dropped (REQ-069); holding Alt at the drop swaps instead, and a
  marker shows the outcome before the drop. Each pointer action has a key: grow and
  shrink keys resize, `swap-last` swaps the focused window with the previous one, step
  moves and the insertion hint place a window, and grouping makes a tab."

Lands as the governing intent for SL-040 (prototype run). Code still swaps until then.
