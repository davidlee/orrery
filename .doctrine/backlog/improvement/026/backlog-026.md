# IMP-026: Rule geometry: axis accessors for share/master-stack; minimum share as an explicit parameter

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the SL-003 audit, RV-010 F-21 and F-22.

- F-21: `SHARE` (src/model/rules.lisp) has two `ecase` branches that differ
  only in which rect slots they use; `MASTER-STACK` splits rects by hand
  instead of via `SPLIT-WEIGHTED`. Add axis accessors in geometry.lisp
  (`rect-span` / `rect-with-span`) before the next axis-aware rule (ADR-004
  lists run h/v and grid).
- F-22: `CLAMP-TRANSFER` reads the special `*minimum-share*`, a hidden input
  to otherwise pure resize functions. Take `:minimum` defaulting to it.
- Commitment-audit observation: `share-h` / `share-v` state their axis twice,
  in code and in their traits; redefining the traits at the REPL changes edge
  moves but not placement. Derive one from the other when adding axis
  accessors.

Update (SL-004 close, 2026-12-04): the axis observation is done. SL-004
PHASE-02 single-sourced it (DEC-021): `share-h` and `share-v` place by
`rule-axis`, and the default handlers read the same trait. F-21 (axis rect
accessors, `master-stack` via `split-weighted`) and F-22 (`:minimum` for
`clamp-transfer`) remain.

## Note (2026-12-08, SL-019 reconcile, REV-024; user reply "approved")

F-21 is half done by SL-019: `master-stack` now places its columns through one `split-weighted` call (src/model/builtin-rules.lisp). The axis rect accessors (`rect-span` / `rect-with-span`) are not built and remain open, with F-22.
