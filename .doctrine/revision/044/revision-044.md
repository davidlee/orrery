# REV REV-044 — reconcile SL-038

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

SL-038 (floating containers) was promoted in place (user, 2026-12-18). A floating
entry may now hold a container, a tree of its own, which three governance sources deny.
Approved by the user in session, 2026-12-18 ("yes" to the proposed passages).

## Reconcile narrative

- [RV-247 F-1] ADR-004 §7: "Floating windows are outside the tree … a tree `child`
  whose item is the window … appends one window entry per floating entry" becomes
  "Floats are outside the tiled tree": an entry's item is a window or a container;
  `show-floating` appends what `item-entries` gives for a container; floats have no gaps
  (DEC-348); each floating container is a picture of its own (`plan-pictures`). The
  diagram's cell line names both kinds.
- [RV-247 F-2] ADR-005: a cell owns one tiled tree, a floating list whose entries may be
  trees, and its view state; a window is a leaf of the tiled tree, a plain floating entry,
  or a leaf of a floating container. Title "one layout tree per cell" becomes "a layout
  per cell". Amendment note added, as REV-042's.
- [RV-247 F-3] SPEC-004: format 9; floating grammar `(WEIGHT MARKS BOX ITEM)`; encoding of
  a gone leaf inside a floating container; format 8 read unconverted (DEC-353); history;
  the "Another format" row; the malformed list; R7 at restore; references.
