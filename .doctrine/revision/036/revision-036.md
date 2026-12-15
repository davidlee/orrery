# REV REV-036 — PRD-001: settle OQ-4 (pads are global) and OQ-10; REQ-017 active; pinned windows in scope

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

CHR-040, from the pads coverage map (`.doctrine/state/pads-coverage-map.md`).
SL-030 answered PRD-001 § 8 OQ-4 and left the tail of OQ-10 stale; SL-029 and
SL-030 left two more drifts. The user agreed rows 1–5 on 2026-12-15.

## Changes

1. PRD-001 § 8 OQ-4. Before: open (global or per context?). After: resolved,
   global (SL-030; DEC-279, DEC-282). A scratchpad (a *pad* in the code) is a
   named context outside the sequence that may hold several windows; one slot
   shows at most one pad over whichever context is current; showing another
   replaces it. Per-context pads not built; more than one output is IMP-004.
2. PRD-001 § 8 OQ-10. Before: "A scratchpad will be the same kind of context
   (IMP-114). OQ-4's global-or-per-context question stays open." After: "A
   scratchpad is the same kind of context (DEC-252; delivered by SL-030). OQ-4
   is resolved."
3. REQ-017 status: pending → active. SL-030 delivered it (plan EX-4 by test;
   VH-1 passed 2026-12-15). REV-035 did not move it.
4. PRD-001 § 2. "Pinned windows" moves from Later into scope (SL-029).
5. REQ-017 statement and criteria, PRD-001 § 6 "Scratchpad toggle". Before:
   a scratchpad's single window. After: its windows (`send-to-pad` adds
   several); § 6 also states that showing a scratchpad replaces any other
   shown one.
