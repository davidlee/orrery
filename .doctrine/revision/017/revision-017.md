# REV REV-017 — reconcile SL-010

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

Basis: user reply "agreed" (2026-12-07, /reconcile SL-010) to the proposed edits, which came from RV-046's Reconciliation Brief.

## Reconcile narrative

- [RV-046 F-3] ADR-004 §6 (modify): the applier reads the stored plan **and the live window list**, and hides every live window the plan does not name (DEC-094).
- [RV-046 F-3] ADR-003 § Negative (modify). Before: "Whole-WM simulation tests ... are not possible without a request seam, because generated requests are plain functions." After: they run on a hand-built WM with recorded requests (`t/fixtures/requests.lisp`). The property suite steps that WM through real entry points (DEC-102).
- [RV-046 F-3] PRD-001 (modify). §6 Closing a context: windows that were only in it become orphans, hidden and brought back by `attach-orphans`; the count is logged (DEC-098). §8 OQ-2: marked answered (DEC-098). §7: the randomized invariant checks run "on a stepped test WM that drives the real entry points with requests recorded (DEC-104)" instead of "against headless river".
- [RV-046 F-3] REQ-006 (modify): "create" is replaced by "switch to a context by position or name (a new name starts one)" (DEC-099). Criterion 1 is restated to match. Criterion 2 gains "if it still exists and was visited" (DEC-104, DEC-105).
- [RV-046 F-3] REQ-007 (modify): criterion 1 says the pull is `attach-window` with an explicit window, and the window is focused for the primary seat (design § Focus history, limits kept). Choosing the window by key waits on a picker (QUE-002, DEC-104).
- [RV-046 F-3] REQ-031 (modify): "the stored plan" becomes "every cell's stored plan" in the statement and criterion 1. The title is unchanged.
- [RV-046 F-3] SPEC-001 (modify): "Today the WM has one cell" becomes one cell per context, read through `current-cell` (DEC-093). In manage step 2, reap clears every cell's stale plan, and adoption inserts into the current context's tree.
- [RV-046 F-3] PRD-002 glossary, "focus history" (modify): one per seat, holding occurrences (a cell and a window); read for one cell, it gives that cell's windows (DEC-095). The design cited this entry as "SPEC-002's glossary"; it is PRD-002's.
- [RV-046 F-3] Statuses: REQ-006 and REQ-007 → active. REQ-008 → in-progress: its per-output criterion waits on IMP-004, and SL-010 meets only switch-and-restore.
- Outside this REV (knowledge records, edited directly; user reply "agreed"): CPT-001 now reads "With one output, each context has a single cell (DEC-093)". A dated note on DEC-008 (RV-046 F-3) says the history holds occurrences (DEC-095). A dated note on DEC-011 (RV-046 F-4) records SL-010's rebindings and discharges CHR-018.
- No change: RFC-001 recommendation 1 already uses DEC-100's wording (0dec98ba). SPEC-002 has no "one cell" wording.
