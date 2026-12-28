# IMP-026: Rule geometry: axis accessors for share/master-stack; minimum share as an explicit parameter

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Landed:** `master-stack` uses `split-weighted` (`src/model/builtin-rules.lisp:254`) [read]; `share` still repeats an axis `ecase` (`:59-68`, also `placed-along:26`) [read]; `src/model/geometry.lisp` has no `rect-span`/`rect-with-span` [read]; `clamp-transfer` still reads `*minimum-share*` (`src/model/resize.lisp:8,14-21`) [read].
- **Left:** Axis rect accessors (`rect-span`/`rect-with-span`) and `:minimum` parameter on `clamp-transfer`.
- **Out of date in the text below:** stale path: `src/model/rules.lisp` no longer exists; now `src/model/builtin-rules.lisp`.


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

## Sketch (agreed by the user, 2026-12-28)

Checked against the code; no behaviour changes.

- **F-21, do.** Add `rect-extent` (RECT's length along an axis) and `rect-slice` (a piece of it
  along an axis) to `src/model/geometry.lisp`. `share` reads the first and `placed-along` the
  second (`src/model/builtin-rules.lisp`). `owner-extent` (`src/model/drag.lisp`) repeats the
  body of `side-extent` (`src/model/plan.lisp`): call it instead. Unit tests for the two new
  functions; the layout tests cover the callers.
- **F-22, drop.** `*minimum-share*` is a documented user setting (SPEC-005, tunables). No caller
  would pass `clamp-transfer` another minimum, and the tests bind the setting. The argument
  would be plumbing without a use.

Then close the item.

## Resolved (2026-12-28)

Done as sketched, in f887abd0: F-21 landed and F-22 was dropped. Gate, perturb and
cold-cache lint are green on that code.
