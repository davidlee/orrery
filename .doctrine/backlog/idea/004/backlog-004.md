# IDE-004: Container selection: raise a per-seat selection from a window to its ancestors; extend it across windows

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the SL-004 design inquiry (user, 2026-12-04; DEC-029 option C, deferred).

Focus is always a window, so container-level commands (set-rule, cycle-rule)
reach only the focused window's container, plus the root through
`cycle-root-rule` (DEC-029). The general answer is a per-seat selection:

- raised from the window to its parent, and so on (i3's `focus parent`), so a
  command can act on any ancestor;
- extended across neighbouring windows by direction, after which setting a
  rule groups the selection (`tree-group`, DEC-026, takes it as OTHERS).

It is state that must be drawn to be usable, like the insertion hint's
lifetime (DEC-025) and the swap cursor (IDE-002). Design the three together
once the WM can render markers (IDE-001, borders). DEC-020's single target
resolver is where "N levels above this window" would be added.

Note 2026-12-04 (SL-005 design): SL-005 builds the drawing pipeline (pictures,
painter, decoration and shell surfaces; DEC-041, DEC-044) but draws only
window rings and tab bars. Selection, the swap cursor (IDE-002) and the
insertion hint (DEC-025) stay deferred so they can be designed together, as
this idea asks. DEC-037's ring stack already has a place for unreserved focus
and cursor rings.

Note 2026-12-05: promoted. Parent/child selection and its drawing → IMP-047;
directional extension and grouping → IDE-007.
