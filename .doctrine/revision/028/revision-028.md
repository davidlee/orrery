# REV REV-028 — SPEC-002: a bar and its client share the inset box

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

ISS-035 moved the inset from the client to the box that a bar and its client
occupy together (`1fc438e7`). SPEC-002 still said that only an unbarred leaf is
inset and that a titled leaf is flush with its tile. The user accepted the look
and asked for this revision (2026-12-11).

## Changes

- SPEC-002, § From tree to plan. Before: "For an unbarred leaf, the evaluator
  insets the rounded tile by its share of the inner gap and its reserved rings.
  A tiled leaf with a title is flush below the title." After: the inset box is
  defined, a bar and its client share it, a container below a bar keeps the
  full tile width, and a folded strip takes no inset.
- SPEC-002, plan table. Before: a bar records its "tile bounds". After: its
  bounds are the inset box, or the whole tile for a folded strip.
- SPEC-002, § Reserve functions. A reserve function may answer `nil` for both
  rects when the rect is too small. The `tabbed` strip is at the top of the
  inset box.

## Not changed

ADR-004 § 6 repeats the old rule ("insets unbarred leaves"; "flush with its own
bar"). It is outside the request and is reported to the user.
