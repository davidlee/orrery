# Notes SL-017: Survive an orrery restart: contexts, trees and membership restored under the same river session

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-07 · reviewing (design run rev 64) · 09b20bec

### Produced
- design.md — eight sections drafted and materialised through the design run; three informal Codex rounds folded in before the formal pass
- DEC-201, DEC-202, DEC-203 — settled from the inquiry-map review (inq-10 to inq-12); amendment notes appended to DEC-193, DEC-195, DEC-196, DEC-197, DEC-199, DEC-200
- RV-074 — formal adversarial pass by Codex, concluded; findings await the responder
- 23 design-target selectors recorded
- no code changed; no gate run needed
- `.doctrine` for SL-017 committed separately from code (see jj log); the working copy also holds another session's SL-016 source edits, left alone

### Learned
- none recorded as memories: the SBCL reader and `sb-posix` facts found while drafting are stated in design.md § The restart state and § The file and the saver

### Open
- RV-074 F-1 to F-9 — undisposed; F-3 and F-6 both turn on where `publish-state` runs and touch DEC-196's wording
- DEC-196 — design refines it (focus compared by value; late-subscriber call); needs the user's view at section review
- DEC-194, DEC-195, DEC-197, DEC-198, DEC-200, DEC-202 — refinements listed in design.md § Code impact and governance, "Refinements of the decisions"; notes on the records are owed at reconcile
- slice-017.md scope — not yet reconciled with DEC-201 to DEC-203 (design run step review.scope)
- SL-016 — still in its first phase; the codec's cell shape rests on its locked design

## 2026-12-07: design surface triage (exploring)

Inputs read: SL-017 scope, REQ-039, research/research.md (restamped; drift was
only the scope absorbing Q4/Q6 answers), ADR-002/003/004/005, SPEC-001
§ Manage sequence, § Shutdown, § Concerns, IMP-008, DEC-173, SL-016 design
(via research). Code: `src/wm/{wm,context,cell,seat}.lisp`.

### Answered by REQ-039 before design (evidence → the design must honour)

- Q2 cadence: "at most a few seconds old" after a crash → write during the
  run, not only at stop.
- Q3 thread, in part: "saving never delays window management" → encode or
  write off the manage path; the open part is how a snapshot crosses threads
  without breaking REQ-027.
- Focus is in scope (criterion 3): the focused window and each container's
  active child. That pulls each seat's occurrence MRU (DEC-095) into the
  persisted form, not just trees.
- "Which one is current" → the context MRU order (DEC-091).

### Open questions (→ inquiries)

1. What the persisted form holds (contexts incl. `visited-p`; cell = tree +
   SL-016 floating list; per-window facts; seat histories).
2. Codec: form, layer, ids kept, window mapping, versioning (Q1, Q5).
3. Restore: pending at construction, applied at the first manage; matching,
   pruning, minter seeding; seats reattaching their history.
4. Publish point: where it fires, registration, what it carries for IMP-008;
   relation to DEC-173 (proposed, attribute-write funnel) (Q8).
5. Thread and cadence: snapshot handoff, debounce, final write at stop;
   ADR-002/REQ-027 vs ADR-004 off-thread reads (Q2, Q3).
6. Session identity, file location, atomic write, permissions (Q7).
7. Degradation and reporting (each bad-file case; river below v4).
8. Verification strategy (pure units; one restart integration test).

### Risks / assumptions

- R1: SL-016 is planned, not implemented. Design against its locked design
  (cell = tree + floating; window carries floating-box).
- A1: river ≥ v4 wherever orrery runs. Below v4: no identifiers → all
  windows are new; a degraded start, not a failure.
- A2 (new, unverified): `wl_seat.name` (e.g. "seat0") is stable across WM
  restarts and can key a seat's history. river's `river_seat_v1` has no
  identifier of its own; it hands out the `wl_seat` (protocol l.1596).
- R2: the persisted file becomes a second holder of the id format (DEC-090).

### Constraining governance

ADR-002, ADR-003, ADR-004, ADR-005; REQ-039, REQ-027, REQ-023 (50 ms p95 key
paths), REQ-026 (feed; a stalled subscriber never delays the WM), REQ-021
(bad input reported, start fresh); DEC-085 (seed minter), DEC-092 (window id ≠
river identifier), DEC-095, DEC-091/099/104, DEC-096, DEC-097, DEC-121
(runtime dir precedent); POL-001, POL-002; STD-001, STD-002, STD-003.
